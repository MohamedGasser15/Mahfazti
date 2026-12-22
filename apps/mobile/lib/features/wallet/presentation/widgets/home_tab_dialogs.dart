part of '../screens/home_tab.dart';

// ignore_for_file: annotate_overrides

mixin _HomeTabDialogs on _HomeTabState {
  //#region Unified 3-in-1 Transaction Sheet (Say / Linear Minimalist)
  Future<void> _showUnifiedAddModal({
    VoiceExpenseResult? prefillFromVoice,
    TransactionType? initialType,
    String? initialAccountId,
    bool initialRecurring = false,
    WalletTransaction? editing,
  }) async {
    final isIOS =
        Platform.isIOS || Theme.of(context).platform == TargetPlatform.iOS;

    if (isIOS) {
      await _showAdaptiveBottomSheet(
        useOpaqueSurface: true,
        isScrollControlled: true,
        showDragHandle: true,
        dismissible: true,
        enableDrag: true,
        initialState: GlassSheetState.full,
        detents: const {GlassSheetDetent.large},
        fullSize: 0.93,
        topBorderRadius: 44,
        fullTopBorderRadius: 40,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        horizontalMargin: 0,
        bottomMargin: 0,
        builder: (context, isGlass, controller) {
          return _UnifiedAddTransactionSheet(
            homeState: this,
            prefillFromVoice: prefillFromVoice,
            initialType: initialType,
            initialAccountId: initialAccountId,
            initialRecurring: initialRecurring,
            editing: editing,
            isGlass: isGlass,
            isPage: false,
          );
        },
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        enableDrag: true,
        isDismissible: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => _UnifiedAddTransactionSheet(
          homeState: this,
          prefillFromVoice: prefillFromVoice,
          initialType: initialType,
          initialAccountId: initialAccountId,
          initialRecurring: initialRecurring,
          editing: editing,
          isGlass: false,
          isPage: false,
        ),
      );
    }
  }

  Future<void> _showEditTransactionDialog(WalletTransaction transaction) {
    // Editing reuses the exact same sheet as "Add Transaction".
    return _showUnifiedAddModal(editing: transaction);
  }

  void _showDeleteConfirmationDialog(WalletTransaction transaction) {
    final isAssetSaleTx =
        (transaction.tags?.contains('asset_sale') ?? false) ||
        (transaction.tags?.contains('asset_liquidation') ?? false);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final confirmMsg = transaction.isBalanceAdjustment
        ? transaction.isTransfer
            ? (isAr
                ? 'حذف العملية هيشيل المبلغ من الحساب الجديد ويرجّعه لحساب المصدر. تكمل؟'
                : 'Deleting this entry removes the amount from the new account and returns it to the source account. Continue?')
            : (isAr
                ? 'حذف العملية هيعكس تأثيرها على رصيد الحساب الحالي. تكمل؟'
                : 'Deleting this entry reverses its effect on the account balance. Continue?')
        : isAssetSaleTx
            ? context.l10n.confirmUndoAssetSaleTransaction(transaction.title)
            : context.l10n.confirmDeleteTransaction(transaction.title);
    if (Platform.isIOS) {
      NeoAlertDialog.show(
        context: context,
        title: context.l10n.deleteTransaction,
        message: confirmMsg,
        actions: [
          NeoDialogAction(
            title: context.l10n.cancel,
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: context.l10n.delete,
            role: NeoDialogActionRole.destructive,
            onPressed: () async {
              HapticFeedback.mediumImpact();
              await _deleteTransaction(transaction);
            },
          ),
        ],
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;

        return AlertDialog(
          backgroundColor: isDarkMode ? const Color(0xFF18181B) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            context.l10n.deleteTransaction,
            style: TextStyle(
              color: isDarkMode ? Colors.white : Colors.black,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            confirmMsg,
            style: TextStyle(
              color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                context.l10n.cancel,
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _deleteTransaction(transaction);
              },
              child: const Text(
                'Delete',
                style: TextStyle(
                  color: Color(0xFFF43F5E),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
  //#endregion

  //#region Add Account Full Page Navigation
  void _showAddAccountModal() async {
    final AccountItem? newAccount = await Navigator.push<AccountItem>(
      context,
      Platform.isIOS
          ? CupertinoPageRoute(
              builder: (_) =>
                  AddAccountScreen(currencyCode: _currencyCode ?? 'EGP'),
            )
          : MaterialPageRoute(
              builder: (_) =>
                  AddAccountScreen(currencyCode: _currencyCode ?? 'EGP'),
            ),
    );

    if (newAccount != null && mounted) {
      // The stocks/crypto flow creates its portfolio and holding before
      // returning. Creating the returned account again duplicates its Home card.
      if (newAccount.isPortfolio) {
        await _refreshData();
        return;
      }
      if (newAccount.isCreditCard) {
        await CreditCardDetailsModal.showSplitExistingBalanceSheet(
          context,
          cardAccount: newAccount,
          isOpeningFlow: true,
          onEnsureCardCreated: (draft) =>
              AccountRepository().createAccount(draft),
          onAbandonPartialCard: (partial) async {
            final deleted = await AccountRepository().deleteAccount(partial.id);
            if (!deleted) {
              throw StateError(
                'The incomplete credit card could not be deleted.',
              );
            }
          },
          onPartialCardCleanupFailed: (partial, error) async {
            if (!mounted) return;
            try {
              await _refreshData();
            } catch (_) {}
            if (!mounted) return;
            MessageService.showError(
              context: context,
              message: Localizations.localeOf(context).languageCode == 'ar'
                  ? 'البطاقة ${partial.name} اتعملت، لكن إعدادها لم يكتمل وتعذر حذفها. افتح تفاصيلها لإكمال الإعداد أو حذفها.'
                  : '${partial.name} was created, but setup is incomplete and the card could not be deleted. Open its details to finish setup or delete it.',
            );
          },
          onCompletedWithCard: (created) {
            if (!mounted) return;
            setState(() {
              _customAccounts.add(created);
              if (_selectedAccountId == 'main' && created.isMain) {
                _selectedAccountId = created.id;
              }
            });
            _saveAccountOverrides();
            _refreshHeroSpend();
            MessageService.showSuccess(
              context: context,
              message: context.l10n.accountAddedSuccess,
            );
            _loadHomeData(forceRefresh: true);
          },
        );
        return;
      }
      try {
        final fundingSourceId = newAccount.initialFinancialAccountId;
        final sourceBeforeCreation = fundingSourceId == null
            ? null
            : _customAccounts.cast<AccountItem?>().firstWhere(
                (account) => account?.id == fundingSourceId,
                orElse: () => null,
              );
        final created = await AccountRepository().createAccount(newAccount);
        if (mounted) {
          setState(() {
            // The repository notifies Home before returning. Only apply the
            // local deduction if a concurrent account refresh has not already
            // delivered the new source balance.
            if (sourceBeforeCreation != null &&
                sourceBeforeCreation.currency == created.currency) {
              final sourceIndex = _customAccounts.indexWhere(
                (account) => account.id == sourceBeforeCreation.id,
              );
              if (sourceIndex >= 0 &&
                  (_customAccounts[sourceIndex].balance -
                              sourceBeforeCreation.balance)
                          .abs() <
                      0.005) {
                final source = _customAccounts[sourceIndex];
                final updatedBalance = source.balance - created.balance;
                _customAccounts[sourceIndex] = source.copyWith(
                  balance: updatedBalance,
                );
                _accountBalancesOverrides.remove(source.id);
              }
            }
            if (!_customAccounts.any((account) => account.id == created.id)) {
              _customAccounts.add(created);
            }
            if (_selectedAccountId == 'main' && created.isMain) {
              _selectedAccountId = created.id;
            }
          });
          await _saveAccountOverrides();
          await _loadAccountOverrides();
          if (!mounted) return;
          _refreshHeroSpend();
          MessageService.showSuccess(
            context: context,
            message: context.l10n.accountAddedSuccess,
          );
          if (created.isSavingsGoal && mounted) {
            await SavingsGoalDetailsModal.showGoalCreatedFundingPrompt(
              context,
              goalAccount: created,
              availableAccounts: _accounts,
              onUpdated: () => _loadHomeData(forceRefresh: true),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          MessageService.showError(context: context, message: e.toString());
        }
      }
    }
  }
  //#endregion

  //#region All Transactions Page Navigation
  void _showAllTransactionsModal(List<WalletTransaction>? transactions) {
    if (_isOpeningAllTransactions) return;
    _isOpeningAllTransactions = true;
    final resolvedAcc = _selectedAccountId == 'all'
        ? null
        : _accounts
              .where(
                (a) =>
                    a.id == _selectedAccountId ||
                    (_selectedAccountId == 'main' && a.isMain),
              )
              .firstOrNull;
    final initialAccountId =
        int.tryParse(_selectedAccountId)?.toString() ??
        (resolvedAcc != null ? int.tryParse(resolvedAcc.id)?.toString() : null);
    final initialAccountName = resolvedAcc?.name;
    Navigator.push(
      context,
      Platform.isIOS
          ? CupertinoPageRoute(
              builder: (_) => TransactionsPage(
                initialTransactions: transactions,
                initialAccountId: initialAccountId,
                initialAccountName: initialAccountName,
                initialFromDate: _startDate,
                initialToDate: _endDate,
                onEditTransaction: _showEditTransactionDialog,
              ),
            )
          : MaterialPageRoute(
              builder: (_) => TransactionsPage(
                initialTransactions: transactions,
                initialAccountId: initialAccountId,
                initialAccountName: initialAccountName,
                initialFromDate: _startDate,
                initialToDate: _endDate,
                onEditTransaction: _showEditTransactionDialog,
              ),
            ),
    ).whenComplete(() {
      _isOpeningAllTransactions = false;
      if (mounted) _loadHomeData();
    });
  }
  //#endregion

  //#region Account Switcher Modal (Quickly switch active wallet)
  void _showAccountSwitcherModal() {
    _showAdaptiveBottomSheet(
      showDragHandle: true,
      builder: (context, isGlass, _) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;

        return Container(
          decoration: isGlass
              ? const BoxDecoration(color: Colors.transparent)
              : BoxDecoration(
                  color: isDarkMode ? const Color(0xFF18181B) : Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border.all(
                    color: isDarkMode
                        ? const Color(0xFF27272A)
                        : const Color(0xFFE4E4E7),
                    width: 1,
                  ),
                ),
          padding: EdgeInsets.fromLTRB(20, isGlass ? 4 : 12, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isGlass)
                Center(
                  child: Container(
                    height: 4,
                    width: 36,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: isDarkMode ? Colors.grey[800] : Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              if (isGlass) const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.selectActiveWallet,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: isDarkMode ? Colors.white : Colors.black,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (isGlass)
                    GlassButton(
                      width: 44,
                      height: 44,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: isDarkMode
                          ? LiquidGlassSettings.ios27Dark.copyWith(
                              glassColor: const Color(0x18FFFFFF),
                              frostOpacity: 0.65,
                            )
                          : LiquidGlassSettings.ios27Light.copyWith(
                              glassColor: const Color(0x80F8F8F8),
                              frostOpacity: 0.65,
                            ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(context);
                      },
                      icon: Icon(
                        CupertinoIcons.xmark,
                        size: 22,
                        color: isDarkMode
                            ? Colors.white
                            : const Color(0xFF18181B),
                      ),
                    )
                  else
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ..._accounts.map((acc) {
                final isSelected = acc.id == _selectedAccountId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedAccountId = acc.id;
                        });
                        _refreshHeroSpend();
                        Navigator.pop(context);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isDarkMode
                                    ? Colors.white.withValues(alpha: 0.1)
                                    : Colors.black.withValues(alpha: 0.05))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? (isDarkMode ? Colors.white : Colors.black)
                                : (isDarkMode
                                      ? const Color(0xFF27272A)
                                      : const Color(0xFFE4E4E7)),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            _buildAccountLogo(acc, isDarkMode, size: 36),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    acc.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: isDarkMode
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                  Text(
                                    _formatAmount(
                                      acc.balance,
                                      currencyCode: acc.currency,
                                    ),
                                    textDirection: ui.TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDarkMode
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? Colors.white
                                      : Colors.black,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 12,
                                  color: isDarkMode
                                      ? Colors.black
                                      : Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
  //#endregion

  //#region Manage Accounts Sheet (Full list, balances, Add Account)
  void _showManageAccountsModal() {
    bool showArchived = false;
    bool isLoadingArchived = false;
    bool didFetchArchived = false;
    List<AccountItem> archivedAccounts = [];
    String searchQuery = '';

    _showAdaptiveBottomSheet(
      useOpaqueSurface: true,
      isScrollControlled: true,
      showDragHandle: true,
      dismissible: true,
      enableDrag: true,
      initialState: GlassSheetState.half,
      detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
      halfSize: 0.69,
      fullSize: 0.93,
      topBorderRadius: 44,
      fullTopBorderRadius: 40,
      bottomBorderRadius: 0,
      fullBottomBorderRadius: 0,
      horizontalMargin: 0,
      bottomMargin: 0,
      builder: (context, isGlass, controller) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        final isAr = Localizations.localeOf(context).languageCode == 'ar';
        final dateFmt = DateFormat('d MMM yyyy', isAr ? 'ar' : 'en');

        return StatefulBuilder(
          builder: (context, setModalState) {
            final accounts = _accounts;

            Future<void> loadArchivedIfNeeded() async {
              if (didFetchArchived || isLoadingArchived) return;
              setModalState(() => isLoadingArchived = true);
              try {
                final all = await AccountRepository().getAccounts(
                  includeArchived: true,
                );
                if (!context.mounted) return;
                setModalState(() {
                  archivedAccounts = all.where((a) => a.isArchived).toList();
                  didFetchArchived = true;
                  isLoadingArchived = false;
                });
              } catch (_) {
                if (!context.mounted) return;
                setModalState(() => isLoadingArchived = false);
              }
            }

            final baseAccounts = showArchived ? archivedAccounts : accounts;
            final q = searchQuery.trim().toLowerCase();
            final displayedAccounts = q.isEmpty
                ? baseAccounts
                : baseAccounts.where((acc) {
                    final nameMatch = acc.name.toLowerCase().contains(q);
                    final numMatch = (acc.accountNumber ?? '')
                        .toLowerCase()
                        .contains(q);
                    final currMatch = acc.currency.toLowerCase().contains(q);
                    return nameMatch || numMatch || currMatch;
                  }).toList();

            return Container(
              height: isGlass
                  ? null
                  : MediaQuery.of(context).size.height * 0.88,
              decoration: isGlass
                  ? const BoxDecoration(color: Colors.transparent)
                  : BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF18181B)
                          : Colors.white,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
              child: Column(
                children: [
                  if (!isGlass)
                    Container(
                      height: 4,
                      width: 36,
                      margin: const EdgeInsets.only(top: 10, bottom: 6),
                      decoration: BoxDecoration(
                        color: isDarkMode ? Colors.grey[800] : Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  if (isGlass) const SizedBox(height: 10),

                  // Minimal Top Bar: [+]  Title  [X]
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                    child: Row(
                      children: [
                        if (!showArchived)
                          Tooltip(
                            message: context.l10n.addNewAccountOrWallet,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.pop(context);
                                  _showAddAccountModal();
                                },
                                borderRadius: BorderRadius.circular(19),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: isDarkMode
                                        ? Colors.white
                                        : const Color(0xFF111827),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 20,
                                    color: isDarkMode
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox(width: 36),
                        Expanded(
                          child: Text(
                            context.l10n.manageAccounts,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: isDarkMode ? Colors.white : Colors.black,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        if (isGlass)
                          GlassButton(
                            width: 38,
                            height: 38,
                            shape: const LiquidOval(),
                            useOwnLayer: true,
                            quality: GlassQuality.premium,
                            settings: isDarkMode
                                ? LiquidGlassSettings.ios27Dark.copyWith(
                                    glassColor: const Color(0x18FFFFFF),
                                    frostOpacity: 0.65,
                                  )
                                : LiquidGlassSettings.ios27Light.copyWith(
                                    glassColor: const Color(0x80F8F8F8),
                                    frostOpacity: 0.65,
                                  ),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.pop(context);
                            },
                            icon: Icon(
                              CupertinoIcons.xmark,
                              size: 18,
                              color: isDarkMode
                                  ? Colors.white
                                  : const Color(0xFF18181B),
                            ),
                          )
                        else
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.pop(context);
                              },
                              borderRadius: BorderRadius.circular(19),
                              child: Container(
                                height: 36,
                                width: 36,
                                decoration: BoxDecoration(
                                  color: isDarkMode
                                      ? const Color(0xFF27272A)
                                      : const Color(0xFFF4F4F5),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 19,
                                  color: isDarkMode
                                      ? Colors.white70
                                      : Colors.black87,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Integrated Search Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: _ManageAccountsSearchField(
                      isDarkMode: isDarkMode,
                      isGlass: isGlass,
                      isAr: isAr,
                      onTap: () {
                        if (controller?.currentState != GlassSheetState.full) {
                          controller?.snapToState(GlassSheetState.full);
                        }
                      },
                      onChanged: (val) =>
                          setModalState(() => searchQuery = val),
                    ),
                  ),

                  // Compact Underline Tabs
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            for (final tabArchived in [false, true])
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setModalState(
                                      () => showArchived = tabArchived,
                                    );
                                    if (tabArchived) {
                                      loadArchivedIfNeeded();
                                    }
                                  },
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Text(
                                          tabArchived
                                              ? (didFetchArchived
                                                    ? '${context.l10n.archivedAccountsTab} (${archivedAccounts.length})'
                                                    : context
                                                          .l10n
                                                          .archivedAccountsTab)
                                              : '${context.l10n.activeAccountsTab} (${accounts.length})',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight:
                                                showArchived == tabArchived
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: showArchived == tabArchived
                                                ? (isDarkMode
                                                      ? Colors.white
                                                      : Colors.black)
                                                : (isDarkMode
                                                      ? Colors.white54
                                                      : Colors.black45),
                                          ),
                                        ),
                                      ),
                                      AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        height: 2.5,
                                        width: showArchived == tabArchived
                                            ? 72
                                            : 0,
                                        decoration: BoxDecoration(
                                          color: isDarkMode
                                              ? Colors.white
                                              : Colors.black,
                                          borderRadius: BorderRadius.circular(
                                            2,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Divider(
                          height: 1,
                          thickness: 0.8,
                          color: isDarkMode
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.07),
                        ),
                      ],
                    ),
                  ),

                  // Ultra-Clean Minimalist List
                  Expanded(
                    child: showArchived && isLoadingArchived
                        ? const Center(child: CupertinoActivityIndicator())
                        : displayedAccounts.isEmpty
                        ? Center(
                            child: Text(
                              searchQuery.isNotEmpty
                                  ? (isAr
                                        ? 'لا توجد نتائج مطابقة'
                                        : 'No matching accounts')
                                  : context.l10n.noArchivedAccounts,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isDarkMode
                                    ? Colors.white54
                                    : Colors.black54,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                            itemCount: displayedAccounts.length,
                            separatorBuilder: (_, index) {
                              final currSelected =
                                  !showArchived &&
                                  displayedAccounts[index].id ==
                                      _selectedAccountId;
                              final nextSelected =
                                  !showArchived &&
                                  index + 1 < displayedAccounts.length &&
                                  displayedAccounts[index + 1].id ==
                                      _selectedAccountId;
                              if (currSelected || nextSelected) {
                                return const SizedBox(height: 4);
                              }
                              return Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 62,
                                  end: 8,
                                ),
                                child: Divider(
                                  height: 1,
                                  thickness: 0.6,
                                  color: isDarkMode
                                      ? Colors.white.withValues(alpha: 0.07)
                                      : Colors.black.withValues(alpha: 0.06),
                                ),
                              );
                            },
                            itemBuilder: (context, index) {
                              final acc = displayedAccounts[index];
                              final isSelected =
                                  !showArchived && acc.id == _selectedAccountId;
                              final isSold = acc.isSold;
                              final badgeColor = isSold
                                  ? (isDarkMode
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFF059669))
                                  : const Color(0xFFEF4444);
                              final actionDate = isSold
                                  ? (acc.soldDate ?? acc.archivedAt)
                                  : acc.archivedAt;
                              final dateLabel = actionDate != null
                                  ? dateFmt.format(actionDate.toLocal())
                                  : '—';

                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    if (showArchived) {
                                      Navigator.pop(context);
                                      _showAssetAccountDetailsModal(acc);
                                    } else {
                                      setState(() {
                                        _selectedAccountId = acc.id;
                                      });
                                      _refreshHeroSpend();
                                      _syncWalletsCarouselToSelected();
                                      Navigator.pop(context);
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? (isDarkMode
                                                ? Colors.white.withValues(
                                                    alpha: 0.08,
                                                  )
                                                : Colors.black.withValues(
                                                    alpha: 0.045,
                                                  ))
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      children: [
                                        _buildAccountLogo(
                                          acc,
                                          isDarkMode,
                                          size: 40,
                                        ),
                                        const SizedBox(width: 12),

                                        // Name & Subtitle
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      acc.name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 15,
                                                        fontWeight: isSelected
                                                            ? FontWeight.w800
                                                            : FontWeight.w700,
                                                        color: isDarkMode
                                                            ? Colors.white
                                                            : Colors.black,
                                                        letterSpacing: -0.2,
                                                      ),
                                                    ),
                                                  ),
                                                  if (showArchived) ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: badgeColor
                                                            .withValues(
                                                              alpha: 0.14,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              5,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        isSold
                                                            ? context
                                                                  .l10n
                                                                  .statusSold
                                                            : context
                                                                  .l10n
                                                                  .statusRemoved,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: badgeColor,
                                                        ),
                                                      ),
                                                    ),
                                                  ] else if (acc.isMain) ...[
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      '★ ${context.l10n.mainAcc}',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: isDarkMode
                                                            ? const Color(
                                                                0xFF34D399,
                                                              )
                                                            : const Color(
                                                                0xFF059669,
                                                              ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              if (showArchived)
                                                Text(
                                                  isSold &&
                                                          acc.soldPrice != null
                                                      ? '${context.l10n.soldOnDate(dateLabel)} · ${_formatAmount(acc.soldPrice!, currencyCode: acc.currency)}'
                                                      : (isSold
                                                            ? context.l10n
                                                                  .soldOnDate(
                                                                    dateLabel,
                                                                  )
                                                            : context.l10n
                                                                  .removedOnDate(
                                                                    dateLabel,
                                                                  )),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w500,
                                                    color: isDarkMode
                                                        ? Colors.white60
                                                        : Colors.black54,
                                                  ),
                                                )
                                              else
                                                Text(
                                                  acc.accountNumber != null &&
                                                          acc
                                                              .accountNumber!
                                                              .isNotEmpty &&
                                                          !acc.isAll &&
                                                          acc.accountNumber !=
                                                              acc.name &&
                                                          acc.accountNumber !=
                                                              context.l10n.cash
                                                      ? '${acc.currency} · ${acc.accountNumber}'
                                                      : (isSelected
                                                            ? (isAr
                                                                  ? 'مختار حاليًا'
                                                                  : 'Currently selected')
                                                            : acc.currency),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w500,
                                                    color: isDarkMode
                                                        ? Colors.white38
                                                        : Colors.black45,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),

                                        if (showArchived)
                                          Icon(
                                            isAr
                                                ? CupertinoIcons.chevron_left
                                                : CupertinoIcons.chevron_right,
                                            size: 16,
                                            color: isDarkMode
                                                ? Colors.white38
                                                : Colors.black38,
                                          )
                                        else ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            _formatAmount(
                                              acc.balance,
                                              currencyCode: acc.currency,
                                            ),
                                            textDirection: ui.TextDirection.ltr,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: isSelected
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              color: isDarkMode
                                                  ? Colors.white
                                                  : Colors.black87,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                          if (!acc.isAll && !acc.isMain) ...[
                                            const SizedBox(width: 4),
                                            Tooltip(
                                              message: context.l10n.setAsMain,
                                              child: IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints(
                                                      minWidth: 30,
                                                      minHeight: 30,
                                                    ),
                                                onPressed: () async {
                                                  HapticFeedback.lightImpact();
                                                  try {
                                                    await AccountRepository()
                                                        .updateAccount(
                                                          acc.copyWith(
                                                            isMain: true,
                                                          ),
                                                        );
                                                    final refreshedAccounts =
                                                        await AccountRepository()
                                                            .getAccounts();
                                                    if (!mounted ||
                                                        !context.mounted) {
                                                      return;
                                                    }
                                                    setState(() {
                                                      _customAccounts
                                                        ..clear()
                                                        ..addAll(
                                                          refreshedAccounts,
                                                        );
                                                    });
                                                    setModalState(() {});
                                                    await _saveAccountOverrides();
                                                    _refreshHeroSpend();
                                                    if (!context.mounted) {
                                                      return;
                                                    }
                                                    MessageService.showSuccess(
                                                      context: context,
                                                      message: context.l10n
                                                          .setAsMainSuccess(
                                                            acc.name,
                                                          ),
                                                    );
                                                  } catch (e) {
                                                    if (!context.mounted) {
                                                      return;
                                                    }
                                                    MessageService.showError(
                                                      context: context,
                                                      message: e.toString(),
                                                    );
                                                  }
                                                },
                                                icon: Icon(
                                                  Icons.star_outline_rounded,
                                                  size: 18,
                                                  color: isDarkMode
                                                      ? Colors.white38
                                                      : Colors.black38,
                                                ),
                                              ),
                                            ),
                                          ],
                                          if (isSelected) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.check_circle_rounded,
                                              size: 18,
                                              color: isDarkMode
                                                  ? const Color(0xFF34D399)
                                                  : const Color(0xFF059669),
                                            ),
                                          ],
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  //#endregion

  //#region Adjust Balance Modal
  Future<double?> _showAdjustBalanceModal(
    AccountItem acc,
    bool isDarkMode,
    bool isAr,
  ) async {
    if (acc.isCreditCard) {
      await CreditCardDetailsModal.show(
        context,
        cardAccount: acc,
        availableSpendableAccounts: _customAccounts,
        onUpdated: () => _loadHomeData(forceRefresh: true),
      );
      return null;
    }
    return HomeTab.showAdjustBalanceSheet(
      context,
      account: acc,
      onSave: (newBal) => _updateAccountBalance(acc.id, newBal),
      availableSourceAccounts: _customAccounts,
      onSaveWithSource: (newBal, sourceId) => _updateAccountBalance(
        acc.id,
        newBal,
        sourceAccountId: sourceId,
      ),
    );
  }
  //#endregion

  //#region Metal Account Details Modal
  void _showMetalAccountDetailsModal(AccountItem acc) {
    MetalAccountDetailsModal.show(
      context,
      account: acc,
      availableFinancialAccounts: _customAccounts,
      onAccountUpdated: () {
        _loadHomeData(forceRefresh: true);
      },
      onAccountDeleted: () {
        setState(() {
          _customAccounts.removeWhere((a) => a.id == acc.id);
          if (_selectedAccountId == acc.id) {
            _selectedAccountId = 'all';
          }
        });
        _loadHomeData(forceRefresh: true);
      },
    );
  }
  //#endregion

  //#region Asset Account Details Modal
  Future<void> _openAssetDetailsById(String assetId) async {
    try {
      final all = await AccountRepository().getAccounts(includeArchived: true);
      final target = all.where((a) => a.id == assetId).firstOrNull;
      if (target == null || !mounted) return;
      _showAssetAccountDetailsModal(target);
    } catch (_) {}
  }

  void _showAssetAccountDetailsModal(AccountItem acc, {String? initialAction}) {
    final financialAccounts = _customAccounts
        .where((a) => a.isLiquidPaymentAccount)
        .toList();
    if (initialAction == 'valuation') {
      AssetAccountDetailsModal.showValuationSheet(
        context,
        account: acc,
        currentValue: acc.balance,
        onAccountUpdated: _refreshAfterAssetMutation,
      );
      return;
    }
    if (initialAction == 'income' || initialAction == 'expense') {
      AssetAccountDetailsModal.showOperatingTransactionSheet(
        context,
        account: acc,
        availableFinancialAccounts: financialAccounts,
        initialIsIncome: initialAction == 'income',
        onAccountUpdated: _refreshAfterAssetMutation,
      );
      return;
    }
    AssetAccountDetailsModal.show(
      context,
      account: acc,
      availableFinancialAccounts: financialAccounts,
      initialAction: initialAction,
      onAccountUpdated: () async {
        await _refreshAfterAssetMutation();
        if (mounted &&
            _selectedAccountId != 'all' &&
            !_accounts.any((a) => a.id == _selectedAccountId)) {
          setState(() {
            _selectedAccountId = _customAccounts.isNotEmpty
                ? _customAccounts
                      .firstWhere(
                        (a) => a.isMain && !a.isArchived,
                        orElse: () => _customAccounts.first,
                      )
                      .id
                : 'all';
          });
        }
      },
      onAccountDeleted: () {
        setState(() {
          _invalidateAssetSummary();
          _customAccounts.removeWhere((a) => a.id == acc.id);
          if (_selectedAccountId == acc.id) {
            _selectedAccountId = _customAccounts.isNotEmpty
                ? _customAccounts
                      .firstWhere(
                        (a) => a.isMain && !a.isArchived,
                        orElse: () => _customAccounts.first,
                      )
                      .id
                : 'all';
          }
        });
        _loadHomeData(forceRefresh: true);
      },
    );
  }
  //#endregion

  //#region Edit Account Modal
  void _showEditAccountModal(AccountItem acc, bool isDarkMode, bool isAr) {
    final nameController = TextEditingController(text: acc.name);
    final nameFocusNode = FocusNode();
    var draft = acc;
    final pageContext = context;
    _showAdaptiveBottomSheet<void>(
      isScrollControlled: true,
      showDragHandle: true,
      dismissible: true,
      enableDrag: true,
      initialState: GlassSheetState.full,
      detents: const {GlassSheetDetent.large},
      fullSize: 0.93,
      topBorderRadius: 44,
      fullTopBorderRadius: 40,
      bottomBorderRadius: 0,
      fullBottomBorderRadius: 0,
      horizontalMargin: 0,
      bottomMargin: 0,
      focusNodes: [nameFocusNode],
      builder: (sheetContext, isGlass, sheetController) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isAccountOffline = _isOffline;
            final foreground = isDarkMode ? Colors.white : Colors.black;
            final secondary = isDarkMode
                ? const Color(0xFFA1A1AA)
                : const Color(0xFF71717A);
            final divider = (isDarkMode ? Colors.white : Colors.black)
                .withValues(alpha: 0.08);
            final surface = isDarkMode
                ? Colors.white.withValues(alpha: 0.055)
                : Colors.white.withValues(alpha: 0.68);

            String typeName(String type) => switch (type) {
              'bank' => context.l10n.bankAccount2,
              'credit_card' => context.l10n.creditAccount,
              'ewallet' => context.l10n.eWallet,
              'cash' => context.l10n.cash2,
              _ => type,
            };

            String providerName() {
              if (draft.type == 'ewallet') {
                for (final wallet in kEWalletProviders) {
                  if (wallet.id == draft.provider) {
                    return isAr ? wallet.titleAr : wallet.titleEn;
                  }
                }
              }
              return draft.bankName ??
                  (draft.provider == null || draft.provider!.isEmpty
                      ? (context.l10n.none)
                      : draft.provider!);
            }

            Future<void> updateDraftAndPersist(AccountItem newDraft) async {
              if (isAccountOffline) {
                MessageService.showError(
                  context: pageContext,
                  message: isAr
                      ? 'لا يمكن تعديل الحساب دون اتصال بالإنترنت.'
                      : 'Cannot edit account while offline.',
                );
                return;
              }
              final prevDraft = draft;
              setModalState(() => draft = newDraft);
              try {
                await _updateAccountDetails(newDraft);
              } catch (error) {
                if (sheetContext.mounted) {
                  setModalState(() => draft = prevDraft);
                  MessageService.showError(
                    context: pageContext,
                    message: error.toString(),
                  );
                }
              }
            }

            void commitName(String val) {
              final trimmed = val.trim();
              if (trimmed.isNotEmpty && trimmed != draft.name) {
                updateDraftAndPersist(draft.copyWith(name: trimmed));
              }
            }

            Widget sectionTitle(String title) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                title,
                style: TextStyle(
                  color: foreground,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            );

            Widget group(List<Widget> rows) => Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: divider, width: 0.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      rows[i],
                      if (i < rows.length - 1)
                        Divider(height: 1, thickness: 0.5, color: divider),
                    ],
                  ],
                ),
              ),
            );

            Widget textValue(String text, {bool muted = false}) => Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: muted ? secondary.withValues(alpha: 0.75) : foreground,
                fontSize: 15,
                fontWeight: muted ? FontWeight.w500 : FontWeight.w700,
              ),
            );

            Widget row(
              String title,
              Widget trailing, {
              VoidCallback? onTap,
              bool chevron = false,
              Widget? leading,
              Color? titleColor,
            }) => Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      if (leading != null) ...[
                        leading,
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            color: titleColor ?? secondary,
                            fontSize: 15,
                            fontWeight: titleColor != null
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      Flexible(child: trailing),
                      if (chevron) ...[
                        const SizedBox(width: 4),
                        Icon(
                          appForwardIconOf(context),
                          size: 15,
                          color: secondary.withValues(alpha: 0.6),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );

            Widget switchRow({
              required String title,
              String? subtitle,
              required bool value,
              required ValueChanged<bool> onChanged,
            }) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: secondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: TextStyle(
                              color: secondary.withValues(alpha: 0.75),
                              fontSize: 12,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (isGlass || Platform.isIOS)
                    Directionality(
                      textDirection: ui.TextDirection.ltr,
                      child: Transform.flip(
                        flipX: isAr,
                        child: GlassSwitch(
                          value: value,
                          useOwnLayer: true,
                          width: 70.0,
                          height: 32.0,
                          activeColor: const Color(0xFF34C759),
                          inactiveColor: isDarkMode
                              ? Colors.white.withValues(alpha: 0.18)
                              : Colors.black.withValues(alpha: 0.10),
                          thumbColor: Colors.white,
                          settings: LiquidGlassSettings(
                            thickness: 24,
                            blur: 16,
                            glassColor: isDarkMode
                                ? Colors.white.withValues(alpha: 0.25)
                                : Colors.white.withValues(alpha: 0.38),
                          ),
                          onChanged: (val) {
                            HapticFeedback.selectionClick();
                            onChanged(val);
                          },
                        ),
                      ),
                    )
                  else
                    Transform.scale(
                      scaleX: 1.12,
                      scaleY: 1.05,
                      child: CupertinoSwitch(
                        value: value,
                        onChanged: onChanged,
                        activeTrackColor: const Color(0xFF34C759),
                      ),
                    ),
                ],
              ),
            );

            late final Future<void> Function() selectWallet;
            late final Future<void> Function() selectBank;

            Future<void> selectType() async {
              String? selected;

              const availableTypes = ['bank', 'credit_card', 'ewallet', 'cash'];
              final otherTypes = availableTypes
                  .where((t) => t != draft.type)
                  .toList();

              if (Platform.isIOS) {
                final actions = otherTypes.map((t) {
                  return NeoDialogAction(
                    title: typeName(t),
                    role: NeoDialogActionRole.standard,
                    onPressed: () => selected = t,
                  );
                }).toList();

                actions.add(
                  NeoDialogAction(
                    title: context.l10n.cancel,
                    role: NeoDialogActionRole.cancel,
                    onPressed: () {},
                  ),
                );

                await NeoAlertDialog.show(
                  context: sheetContext,
                  title: context.l10n.accountType,
                  isDark: isDarkMode,
                  actions: actions,
                );
              } else {
                selected = await showDialog<String>(
                  context: sheetContext,
                  builder: (dialogContext) => Directionality(
                    textDirection: isAr
                        ? ui.TextDirection.rtl
                        : ui.TextDirection.ltr,
                    child: SimpleDialog(
                      title: Text(context.l10n.accountType),
                      children: otherTypes.map((t) {
                        return SimpleDialogOption(
                          onPressed: () => Navigator.pop(dialogContext, t),
                          child: Text(typeName(t)),
                        );
                      }).toList(),
                    ),
                  ),
                );
              }

              if (selected == null ||
                  selected == draft.type ||
                  !sheetContext.mounted) {
                return;
              }
              if (selected == 'credit_card' && draft.type != 'credit_card') {
                final converted = await _showAdaptiveBottomSheet<AccountItem?>(
                  isScrollControlled: true,
                  showDragHandle: true,
                  useOpaqueSurface: true,
                  initialState: GlassSheetState.full,
                  detents: const {GlassSheetDetent.large},
                  fullSize: 0.93,
                  topBorderRadius: 44,
                  fullTopBorderRadius: 40,
                  builder: (modalContext, isGlass, sheetController) =>
                      _ConvertToCreditCardSheet(
                        account: draft,
                        availablePaidFromAccounts: _customAccounts
                            .where(
                              (a) => a.id != draft.id && a.isLiquidPaymentAccount,
                            )
                            .toList(),
                        accountLogo: _buildAccountLogo(
                          draft,
                          isDarkMode,
                          size: 44,
                        ),
                        isDarkMode: isDarkMode,
                        isAr: isAr,
                        isGlass: isGlass,
                        onConfirm: (convertedItem) async {
                          await _updateAccountDetails(convertedItem);
                          if (sheetContext.mounted) {
                            setModalState(() => draft = convertedItem);
                          }
                        },
                      ),
                );
                if (converted != null && sheetContext.mounted) {
                  await selectBank();
                }
                return;
              }
              final updated = draft.copyWith(
                type: selected,
                clearProvider: true,
                clearBankName: true,
                clearAccountNumber: true,
                clearCardNumbers: true,
                clearNotificationMethod: true,
                clearCreditLimit: selected != 'credit_card',
                clearBillingDay: selected != 'credit_card',
                clearDueDay: selected != 'credit_card',
                clearMinPaymentPercentage: selected != 'credit_card',
                receiveAtmWithdrawals: selected == 'cash',
                autoAddInstapayFee: false,
              );
              await updateDraftAndPersist(updated);

              // Immediately open provider picker if switching to ewallet
              if (selected == 'ewallet' && sheetContext.mounted) {
                await selectWallet();
              }
            }

            selectBank = () async {
              final bankLabel = await _showAdaptiveBottomSheet<String>(
                isScrollControlled: true,
                showDragHandle: true,
                initialState: GlassSheetState.full,
                detents: const {GlassSheetDetent.large},
                fullSize: 0.85,
                topBorderRadius: 38,
                fullTopBorderRadius: 36,
                bottomBorderRadius: 0,
                fullBottomBorderRadius: 0,
                horizontalMargin: 0,
                bottomMargin: 0,
                builder: (pickerContext, isGlass, sheetController) =>
                    BankPickerScreen(
                      initialBank: draft.bankName,
                      isModal: true,
                    ),
              );
              if (bankLabel == null || !sheetContext.mounted) return;
              String? institutionId;
              final allBanks = [
                ...BankRepository().cachedBanks,
                ...kAllEgyptianBanks,
              ];
              for (final bank in allBanks) {
                if (bank.cleanName(true).toLowerCase() ==
                        bankLabel.toLowerCase() ||
                    bank.cleanName(false).toLowerCase() ==
                        bankLabel.toLowerCase() ||
                    bank.nameAr.toLowerCase() == bankLabel.toLowerCase() ||
                    bank.nameEn.toLowerCase() == bankLabel.toLowerCase() ||
                    bank.id.toLowerCase() == bankLabel.toLowerCase()) {
                  institutionId = bank.id;
                  break;
                }
              }
              final updated = draft.copyWith(
                bankName: bankLabel,
                provider: institutionId,
                clearProvider: institutionId == null,
              );
              await updateDraftAndPersist(updated);
            };

            selectWallet = () async {
              final cardBgColor = isDarkMode
                  ? const Color(0xFF141418)
                  : Colors.white;
              final borderColor = isDarkMode
                  ? Colors.white.withValues(alpha: 0.10)
                  : const Color(0xFFE4E4E7);

              final selectedId = await _showAdaptiveBottomSheet<String>(
                isScrollControlled: true,
                showDragHandle: true,
                initialState: GlassSheetState.full,
                detents: const {GlassSheetDetent.large},
                fullSize: 0.85,
                builder: (pickerContext, isGlass, sheetController) =>
                    Directionality(
                      textDirection: isAr
                          ? ui.TextDirection.rtl
                          : ui.TextDirection.ltr,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              context.l10n.selectEWallet,
                              style: TextStyle(
                                color: foreground,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.selectYourMobileWalletToConfigure,
                              style: TextStyle(
                                color: secondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Expanded(
                              child: ListView(
                                physics: const BouncingScrollPhysics(),
                                padding: EdgeInsets.zero,
                                children: [
                                  ...kEWalletProviders.map((w) {
                                    final isSelected = draft.provider == w.id;
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => Navigator.pop(
                                            pickerContext,
                                            w.id,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? (isDarkMode
                                                        ? const Color(
                                                            0xFF1E1E24,
                                                          )
                                                        : const Color(
                                                            0xFFF4F4F6,
                                                          ))
                                                  : cardBgColor,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: isSelected
                                                    ? (isDarkMode
                                                          ? Colors.white54
                                                          : Colors.black87)
                                                    : borderColor,
                                                width: isSelected ? 1.4 : 1.0,
                                              ),
                                              boxShadow: isDarkMode
                                                  ? null
                                                  : [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.02,
                                                            ),
                                                        blurRadius: 6,
                                                        offset: const Offset(
                                                          0,
                                                          2,
                                                        ),
                                                      ),
                                                    ],
                                            ),
                                            child: Row(
                                              children: [
                                                _buildAccountLogo(
                                                  AccountItem(
                                                    id: '',
                                                    name: '',
                                                    type: 'ewallet',
                                                    balance: 0,
                                                    icon: w.icon,
                                                    provider: w.id,
                                                  ),
                                                  isDarkMode,
                                                  size: 44,
                                                ),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: Text(
                                                    isAr
                                                        ? w.titleAr
                                                        : w.titleEn,
                                                    style: TextStyle(
                                                      fontSize: 15.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: -0.2,
                                                      color: isDarkMode
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF09090B,
                                                            ),
                                                    ),
                                                  ),
                                                ),
                                                Icon(
                                                  appForwardIconOf(context),
                                                  size: 15,
                                                  color: isDarkMode
                                                      ? const Color(0xFF71717A)
                                                      : const Color(0xFFD4D4D8),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              );
              if (selectedId == null || !sheetContext.mounted) return;
              final selected = kEWalletProviders.firstWhere(
                (wallet) => wallet.id == selectedId,
              );
              final updated = draft.copyWith(
                provider: selectedId,
                clearBankName: true,
                autoAddInstapayFee: selectedId == 'instapay'
                    ? draft.autoAddInstapayFee
                    : false,
                icon: selected.icon,
              );
              await updateDraftAndPersist(updated);
            };

            Future<void> selectIcon(BuildContext rowContext) async {
              final renderBox = rowContext.findRenderObject() as RenderBox?;
              final selected = await showCupertinoIconPicker(
                sheetContext,
                widgetRenderBox: renderBox,
                selectedIcon: draft.icon,
                isDarkMode: isDarkMode,
                isAr: isAr,
                title: context.l10n.accountIcon,
              );
              if (selected != null && sheetContext.mounted) {
                final updated = draft.copyWith(icon: selected);
                await updateDraftAndPersist(updated);
              }
            }

            Future<void> editCards() async {
              final result = await _showAdaptiveBottomSheet<List<String>>(
                isScrollControlled: true,
                showDragHandle: true,
                initialState: GlassSheetState.full,
                detents: const {GlassSheetDetent.large},
                fullSize: 0.85,
                builder: (modalContext, isGlass, sheetController) =>
                    CardNumbersModalSheet(
                      initialCards: draft.cardNumbers ?? [],
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                      isGlass: isGlass,
                    ),
              );
              if (result == null || !sheetContext.mounted) return;
              final updated = result.isEmpty
                  ? draft.copyWith(clearCardNumbers: true)
                  : draft.copyWith(cardNumbers: result);
              await updateDraftAndPersist(updated);
            }

            Future<void> editSmsPhrases() async {
              final result = await _showAdaptiveBottomSheet<String>(
                isScrollControlled: true,
                showDragHandle: true,
                initialState: GlassSheetState.full,
                detents: const {GlassSheetDetent.large},
                fullSize: 0.72,
                builder: (modalContext, isGlass, sheetController) =>
                    SmsPhrasesModalSheet(
                      initialPhrase: draft.note ?? '',
                      isDarkMode: isDarkMode,
                      isAr: isAr,
                      isGlass: isGlass,
                    ),
              );
              if (result == null || !sheetContext.mounted) return;
              final trimmed = result.trim();
              final updated = draft.copyWith(
                note: trimmed.isEmpty ? null : trimmed,
              );
              await updateDraftAndPersist(updated);
            }

            Future<void> adjustBalance() async {
              final next = await _showAdjustBalanceModal(
                draft,
                isDarkMode,
                isAr,
              );
              if (next != null && sheetContext.mounted) {
                final updated = draft.copyWith(balance: next);
                await updateDraftAndPersist(updated);
              }
            }

            Future<void> deleteAccount() async {
              if (isAccountOffline) {
                MessageService.showError(
                  context: pageContext,
                  message: isAr
                      ? 'لا يمكن حذف الحساب دون اتصال بالإنترنت.'
                      : 'Cannot delete account while offline.',
                );
                return;
              }
              if (draft.isMain) {
                MessageService.showError(
                  context: pageContext,
                  message: context.l10n.theDefaultAccountCannotBeDeleted,
                );
                return;
              }
              bool? confirmed;
              if (Platform.isIOS) {
                bool iosConfirmed = false;
                await NeoAlertDialog.show(
                  context: sheetContext,
                  title: context.l10n.deleteAccount,
                  message: context.l10n.accountWillBeDeleted(draft.name),
                  isDark: isDarkMode,
                  actions: [
                    DialogAction(
                      title: context.l10n.cancel,
                      role: DialogActionRole.cancel,
                      onPressed: () {},
                    ),
                    DialogAction(
                      title: context.l10n.delete,
                      role: DialogActionRole.destructive,
                      onPressed: () => iosConfirmed = true,
                    ),
                  ],
                );
                confirmed = iosConfirmed;
              } else {
                confirmed = await showDialog<bool>(
                  context: sheetContext,
                  builder: (dlgCtx) => AlertDialog(
                    title: Text(context.l10n.deleteAccount),
                    content: Text(
                      context.l10n.accountWillBeDeleted(draft.name),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dlgCtx, false),
                        child: Text(context.l10n.cancel),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dlgCtx, true),
                        child: Text(
                          context.l10n.delete,
                          style: const TextStyle(color: Color(0xFFF43F5E)),
                        ),
                      ),
                    ],
                  ),
                );
              }
              if (confirmed != true || !sheetContext.mounted) return;
              try {
                await AccountRepository().deleteAccount(draft.id);
                if (!mounted) return;
                setState(() {
                  _customAccounts.removeWhere((item) => item.id == draft.id);
                  if (_selectedAccountId == draft.id) {
                    if (_customAccounts.isEmpty) {
                      _selectedAccountId = 'all';
                    } else {
                      _selectedAccountId = _customAccounts
                          .firstWhere(
                            (item) => item.isMain,
                            orElse: () => _customAccounts.first,
                          )
                          .id;
                    }
                  }
                });
                await _saveAccountOverrides();
                if (!sheetContext.mounted) return;
                Navigator.pop(sheetContext);
                MessageService.showSuccess(
                  context: pageContext,
                  message: context.l10n.accountDeleted,
                );
              } catch (error) {
                MessageService.showError(
                  context: pageContext,
                  message: error.toString(),
                );
              }
            }

            Future<void> editCreditLimit() async {
              final ctrl = TextEditingController(
                text: draft.creditLimit != null && draft.creditLimit! > 0
                    ? MoneyFormatter.format(draft.creditLimit!)
                    : '',
              );
              final ok = await _showCreditNumberEditorDialog(
                hostContext: sheetContext,
                title: context.l10n.creditLimitLabel,
                hint: '0.00',
                prefixText: draft.currency,
                controller: ctrl,
                formatThousands: true,
                allowDecimals: true,
                isDarkMode: isDarkMode,
                isAr: isAr,
              );
              if (ok != true || !sheetContext.mounted) return;
              final parsed = double.tryParse(
                ctrl.text.trim().replaceAll(',', ''),
              );
              if (parsed == null || parsed <= 0) {
                MessageService.showWarning(
                  context: pageContext,
                  message: isAr
                      ? 'أدخل حداً ائتمانياً صحيحاً أكبر من 0'
                      : 'Enter a valid credit limit greater than 0',
                );
                return;
              }
              await updateDraftAndPersist(draft.copyWith(creditLimit: parsed));
            }

            Future<void> editDayField({
              required String title,
              required int? currentDay,
              required ValueChanged<int> onSave,
            }) async {
              final ctrl = TextEditingController(
                text: currentDay != null ? '$currentDay' : '',
              );
              final ok = await _showCreditNumberEditorDialog(
                hostContext: sheetContext,
                title: title,
                hint: '1–31',
                controller: ctrl,
                formatThousands: false,
                allowDecimals: false,
                isDarkMode: isDarkMode,
                isAr: isAr,
              );
              if (ok != true || !sheetContext.mounted) return;
              final parsed = int.tryParse(ctrl.text.trim());
              if (parsed == null || parsed < 1 || parsed > 31) {
                MessageService.showWarning(
                  context: pageContext,
                  message: isAr
                      ? 'أدخل يوماً صحيحاً بين 1 و 31'
                      : 'Enter a valid day between 1 and 31',
                );
                return;
              }
              onSave(parsed);
            }

            Future<void> editMinPaymentPercentage() async {
              final ctrl = TextEditingController(
                text: draft.minPaymentPercentage != null
                    ? (draft.minPaymentPercentage! % 1 == 0
                          ? draft.minPaymentPercentage!.toInt().toString()
                          : draft.minPaymentPercentage!.toStringAsFixed(2))
                    : '',
              );
              final ok = await _showCreditNumberEditorDialog(
                hostContext: sheetContext,
                title: isAr
                    ? 'الحد الأدنى للسداد (%)'
                    : 'Minimum payment (%)',
                hint: '5',
                suffixText: '%',
                controller: ctrl,
                formatThousands: false,
                allowDecimals: true,
                isDarkMode: isDarkMode,
                isAr: isAr,
              );
              if (ok != true || !sheetContext.mounted) return;
              final parsed = double.tryParse(
                ctrl.text.trim().replaceAll(',', ''),
              );
              if (parsed == null || parsed < 0 || parsed > 100) {
                MessageService.showWarning(
                  context: pageContext,
                  message: isAr
                      ? 'أدخل نسبة صحيحة بين 0 و 100'
                      : 'Enter a valid percentage between 0 and 100',
                );
                return;
              }
              await updateDraftAndPersist(
                draft.copyWith(minPaymentPercentage: parsed),
              );
            }

            Future<void> selectFundingSource() async {
              final liquidAccounts = _customAccounts
                  .where((a) => a.id != draft.id && a.isLiquidPaymentAccount)
                  .toList();
              final result = await CreditCardDetailsModal.showAccountPickerSheet(
                hostContext: sheetContext,
                wallets: liquidAccounts,
                selectedAccountId: draft.defaultPaymentAccountId,
                isAr: isAr,
                title: context.l10n.fundingSourceLabel,
                subtitle: isAr
                    ? 'الحساب الذي تسدد منه هذه البطاقة عادةً'
                    : 'The account you usually pay this card from',
                includeNoneOption: true,
              );
              if (result == null || !result.picked || !sheetContext.mounted) {
                return;
              }
              final pickedId = result.account != null
                  ? int.tryParse(result.account!.id)
                  : null;
              await updateDraftAndPersist(
                draft.copyWith(
                  defaultPaymentAccountId: pickedId,
                  clearDefaultPaymentAccountId: pickedId == null,
                ),
              );
            }

            Future<void> updateAvailableCreditQuick() async {
              if (isAccountOffline) {
                MessageService.showError(
                  context: pageContext,
                  message: isAr
                      ? 'لا يمكن تحديث الرصيد دون اتصال بالإنترنت.'
                      : 'Cannot update available credit while offline.',
                );
                return;
              }
              final limit = draft.creditLimit ?? 0;
              if (limit <= 0) {
                await editCreditLimit();
                return;
              }
              final currentAvail = (limit - draft.balance).clamp(0.0, limit);
              final ctrl = TextEditingController(
                text: MoneyFormatter.format(currentAvail),
              );
              final ok = await _showCreditNumberEditorDialog(
                hostContext: sheetContext,
                title: isAr
                    ? 'تحديث الرصيد المتاح'
                    : 'Update available credit',
                hint: '0.00',
                prefixText: draft.currency,
                controller: ctrl,
                formatThousands: true,
                allowDecimals: true,
                isDarkMode: isDarkMode,
                isAr: isAr,
              );
              if (ok != true || !sheetContext.mounted) return;
              final parsed = double.tryParse(
                ctrl.text.trim().replaceAll(',', ''),
              );
              if (parsed == null || parsed < 0 || parsed > limit) {
                MessageService.showWarning(
                  context: pageContext,
                  message: isAr
                      ? 'أدخل قيمة صحيحة بين 0 و ${MoneyFormatter.format(limit)}'
                      : 'Enter a valid amount between 0 and ${MoneyFormatter.format(limit)}',
                );
                return;
              }
              final newDebt = (limit - parsed).clamp(0.0, limit);
              try {
                await CreditCardRepository().updateAvailableCredit(
                  accountId: draft.id,
                  newAvailableCredit: parsed,
                );
                if (sheetContext.mounted) {
                  setModalState(() => draft = draft.copyWith(balance: newDebt));
                }
                await _loadHomeData(forceRefresh: true);
              } catch (e) {
                if (sheetContext.mounted) {
                  MessageService.showError(
                    context: pageContext,
                    message: e.toString().replaceFirst('Exception: ', ''),
                  );
                }
              }
            }

            final manageRows = <Widget>[
              if (draft.type == 'credit_card') ...[
                row(
                  context.l10n.trackAnInstallment,
                  const SizedBox.shrink(),
                  leading: Icon(
                    CupertinoIcons.calendar,
                    size: 18,
                    color: foreground,
                  ),
                  titleColor: foreground,
                  onTap: () async {
                    await CreditCardDetailsModal.show(
                      sheetContext,
                      cardAccount: draft,
                      availableSpendableAccounts: _customAccounts,
                      onUpdated: () => _loadHomeData(forceRefresh: true),
                    );
                  },
                  chevron: false,
                ),
                row(
                  context.l10n.updateAvailableCreditLabel,
                  const SizedBox.shrink(),
                  leading: Icon(
                    CupertinoIcons.arrow_up_arrow_down,
                    size: 18,
                    color: foreground,
                  ),
                  titleColor: foreground,
                  onTap: updateAvailableCreditQuick,
                  chevron: false,
                ),
              ] else
                row(
                  context.l10n.adjustBalance,
                  const SizedBox.shrink(),
                  leading: Icon(
                    CupertinoIcons.arrow_up_arrow_down,
                    size: 18,
                    color: foreground,
                  ),
                  titleColor: foreground,
                  onTap: adjustBalance,
                  chevron: false,
                ),
              row(
                context.l10n.delete,
                const SizedBox.shrink(),
                leading: const Icon(
                  CupertinoIcons.trash,
                  size: 18,
                  color: Color(0xFFFF3B30),
                ),
                titleColor: const Color(0xFFFF3B30),
                onTap: deleteAccount,
                chevron: false,
              ),
            ];

            final detailRows = <Widget>[
              row(
                context.l10n.accountName,
                SizedBox(
                  width: 170,
                  child: CupertinoTextField(
                    controller: nameController,
                    focusNode: nameFocusNode,
                    textAlign: TextAlign.end,
                    textDirection: isAr
                        ? ui.TextDirection.rtl
                        : ui.TextDirection.ltr,
                    padding: EdgeInsets.zero,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: null,
                    cursorColor: foreground,
                    placeholder: context.l10n.accountName,
                    placeholderStyle: TextStyle(
                      color: secondary.withValues(alpha: 0.5),
                      fontSize: 15,
                    ),
                    onSubmitted: commitName,
                    onEditingComplete: () => commitName(nameController.text),
                    onTapOutside: (_) {
                      nameFocusNode.unfocus();
                      commitName(nameController.text);
                    },
                  ),
                ),
                onTap: () => nameFocusNode.requestFocus(),
              ),
            ];

            // Icon & Color visibility logic:
            // - E-wallet: shown ONLY if NO provider is chosen. Hidden once provider is selected.
            // - Bank / Credit Card: shown ONLY if NO bank/provider is chosen. Hidden once bank is selected.
            // - Other accounts (cash, savings, gold, etc.): always shown.
            final normDraftType = draft.type.toLowerCase().replaceAll(
              RegExp(r'[-_ ]'),
              '',
            );
            final hasEWalletProvider =
                (normDraftType == 'ewallet' || normDraftType == 'wallet') &&
                draft.provider != null &&
                draft.provider!.trim().isNotEmpty &&
                draft.provider != 'other';

            final hasBankProvider =
                (normDraftType == 'bank' ||
                    normDraftType == 'creditcard' ||
                    normDraftType == 'credit') &&
                ((draft.bankName != null &&
                        draft.bankName!.trim().isNotEmpty &&
                        draft.bankName != 'لا يوجد' &&
                        draft.bankName != 'None') ||
                    (draft.provider != null &&
                        draft.provider!.trim().isNotEmpty));

            final shouldShowIconRow = !hasEWalletProvider && !hasBankProvider;

            if (shouldShowIconRow) {
              detailRows.add(
                Builder(
                  builder: (rowContext) => row(
                    context.l10n.iconColor,
                    Icon(draft.icon, color: foreground, size: 22),
                    onTap: () => selectIcon(rowContext),
                    chevron: true,
                  ),
                ),
              );
            }

            // Account Type
            detailRows.add(
              row(
                context.l10n.accountType,
                textValue(typeName(draft.type), muted: true),
                onTap: selectType,
                chevron: true,
              ),
            );

            // Bank or App (if bank or credit_card)
            if (draft.type == 'bank' || draft.type == 'credit_card') {
              detailRows.add(
                row(
                  context.l10n.bankOrApp,
                  textValue(
                    providerName(),
                    muted:
                        draft.bankName == null &&
                        (draft.provider == null || draft.provider!.isEmpty),
                  ),
                  onTap: selectBank,
                  chevron: true,
                ),
              );
            } else if (draft.type == 'ewallet') {
              detailRows.add(
                row(
                  context.l10n.provider,
                  textValue(
                    providerName(),
                    muted: draft.provider == null || draft.provider!.isEmpty,
                  ),
                  onTap: selectWallet,
                  chevron: true,
                ),
              );
            }

            // Currency (non-editable / read-only)
            detailRows.add(
              row(context.l10n.currency, textValue(draft.currency)),
            );

            // Credit Card specific details (Credit Limit, Payment due, Bill day, Minimum payment)
            if (draft.type == 'credit_card') {
              detailRows.add(
                row(
                  context.l10n.creditLimitLabel,
                  textValue(
                    draft.creditLimit != null && draft.creditLimit! > 0
                        ? MoneyFormatter.format(draft.creditLimit!)
                        : context.l10n.none,
                    muted: draft.creditLimit == null || draft.creditLimit! <= 0,
                  ),
                  onTap: editCreditLimit,
                ),
              );
              detailRows.add(
                row(
                  context.l10n.paymentDueLabel,
                  textValue(
                    draft.dueDay != null
                        ? '${draft.dueDay}'
                        : context.l10n.none,
                    muted: draft.dueDay == null,
                  ),
                  onTap: () => editDayField(
                    title: context.l10n.paymentDueLabel,
                    currentDay: draft.dueDay,
                    onSave: (day) =>
                        updateDraftAndPersist(draft.copyWith(dueDay: day)),
                  ),
                ),
              );
              detailRows.add(
                row(
                  context.l10n.billDayLabel,
                  textValue(
                    draft.billingDay != null
                        ? '${draft.billingDay}'
                        : context.l10n.none,
                    muted: draft.billingDay == null,
                  ),
                  onTap: () => editDayField(
                    title: context.l10n.billDayLabel,
                    currentDay: draft.billingDay,
                    onSave: (day) =>
                        updateDraftAndPersist(draft.copyWith(billingDay: day)),
                  ),
                ),
              );
              detailRows.add(
                row(
                  context.l10n.minimumPaymentPct,
                  textValue(
                    draft.minPaymentPercentage != null
                        ? (draft.minPaymentPercentage! % 1 == 0
                              ? '${draft.minPaymentPercentage!.toInt()}'
                              : draft.minPaymentPercentage!.toStringAsFixed(2))
                        : context.l10n.none,
                    muted: draft.minPaymentPercentage == null,
                  ),
                  onTap: editMinPaymentPercentage,
                ),
              );
            }

            // Card numbers
            detailRows.add(
              row(
                context.l10n.cardNumbers,
                textValue(
                  (draft.cardNumbers ?? []).isEmpty
                      ? (context.l10n.none)
                      : draft.cardNumbers!.join(', '),
                  muted: (draft.cardNumbers ?? []).isEmpty,
                ),
                onTap: editCards,
                chevron: true,
              ),
            );

            // SMS phrases
            detailRows.add(
              row(
                context.l10n.smsPhrases,
                textValue(
                  (draft.note?.isNotEmpty ?? false)
                      ? draft.note!
                      : (context.l10n.none),
                  muted: draft.note == null || draft.note!.isEmpty,
                ),
                onTap: editSmsPhrases,
                chevron: true,
              ),
            );

            // Funding source (Paid from) for credit cards
            if (draft.type == 'credit_card') {
              final fundingAccount = draft.defaultPaymentAccountId != null
                  ? _customAccounts
                        .where(
                          (a) =>
                              int.tryParse(a.id) ==
                              draft.defaultPaymentAccountId,
                        )
                        .firstOrNull
                  : null;
              detailRows.add(
                row(
                  context.l10n.fundingSourceLabel,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: textValue(
                          fundingAccount?.name ??
                              (context.l10n.noAccountLabel),
                          muted: fundingAccount == null,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        CupertinoIcons.chevron_down,
                        size: 14,
                        color: secondary.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                  onTap: selectFundingSource,
                ),
              );
            }

            // Counted in totals
            detailRows.add(
              switchRow(
                title: context.l10n.countedInTotals,
                value: !draft.excludeFromTotal,
                onChanged: (value) async {
                  final updated = draft.copyWith(excludeFromTotal: !value);
                  await updateDraftAndPersist(updated);
                },
              ),
            );

            // Add InstaPay fee automatically (for bank, credit_card, or ewallet instapay)
            if (draft.type == 'bank' ||
                draft.type == 'credit_card' ||
                (draft.type == 'ewallet' && draft.provider == 'instapay')) {
              detailRows.add(
                switchRow(
                  title: context.l10n.addInstapayFeeAutomatically,
                  subtitle: context.l10n.turnOffIfYourBankS,
                  value: draft.autoAddInstapayFee,
                  onChanged: (value) async {
                    final updated = draft.copyWith(autoAddInstapayFee: value);
                    await updateDraftAndPersist(updated);
                  },
                ),
              );
            }

            // ATM withdrawals land here (for cash)
            if (draft.type == 'cash') {
              detailRows.add(
                switchRow(
                  title: context.l10n.atmWithdrawalsLandHere,
                  subtitle: context.l10n.cashYouWithdrawIsAddedTo,
                  value: draft.receiveAtmWithdrawals,
                  onChanged: (value) async {
                    final updated = draft.copyWith(
                      receiveAtmWithdrawals: value,
                    );
                    await updateDraftAndPersist(updated);
                  },
                ),
              );
            }

            // Default account toggle
            detailRows.add(
              switchRow(
                title: context.l10n.defaultAccount,
                value: draft.isMain,
                onChanged: (value) async {
                  if (value) {
                    final updated = draft.copyWith(isMain: true);
                    await updateDraftAndPersist(updated);
                  }
                },
              ),
            );

            final formattedBalance = MoneyFormatter.format(draft.balance.abs());
            final currencySymbol = getCurrencySymbol(
              draft.currency,
              isAr: isAr,
            );

            Widget buildGlassCloseButton() {
              if (isGlass) {
                return GlassButton(
                  width: 44,
                  height: 44,
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: isDarkMode
                      ? LiquidGlassSettings.ios27Dark.copyWith(
                          glassColor: const Color(0x18FFFFFF),
                          frostOpacity: 0.65,
                        )
                      : LiquidGlassSettings.ios27Light.copyWith(
                          glassColor: const Color(0x80F8F8F8),
                          frostOpacity: 0.65,
                        ),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    commitName(nameController.text);
                    Navigator.pop(sheetContext);
                  },
                  icon: Icon(
                    CupertinoIcons.xmark,
                    size: 22,
                    color: isDarkMode ? Colors.white : const Color(0xFF18181B),
                  ),
                );
              }
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    commitName(nameController.text);
                    Navigator.pop(sheetContext);
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF18181B)
                          : const Color(0xFFF4F4F5),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDarkMode
                            ? const Color(0xFF27272A)
                            : const Color(0xFFE4E4E7),
                        width: 1,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.close_rounded,
                        size: 24,
                        color: isDarkMode ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ),
                ),
              );
            }

            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                FocusScope.of(context).unfocus();
                commitName(nameController.text);
              },
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: !isGlass ? MediaQuery.of(context).viewInsets.bottom : 0,
                ),
                child: Directionality(
                  textDirection: isAr
                      ? ui.TextDirection.rtl
                      : ui.TextDirection.ltr,
                  child: Stack(
                    children: [
                      // Scrollable content (flows under the floating button)
                      Positioned.fill(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.only(
                          left: 20,
                          right: 20,
                          top: isGlass ? 68 : 60,
                          bottom:
                              isGlass &&
                                  MediaQuery.of(context).viewInsets.bottom > 0
                              ? MediaQuery.of(context).viewInsets.bottom + 20
                              : 32,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 6),

                            if (isAccountOffline) ...[
                              Container(
                                key: const ValueKey('account_details_offline_notice'),
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: surface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: divider, width: 0.6),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.cloud_off_rounded,
                                      size: 16,
                                      color: isDarkMode
                                          ? Colors.amber[300]
                                          : Colors.amber[800],
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        () {
                                          final ts = _lastUpdatedAt?.toLocal();
                                          final label = ts != null
                                              ? DateFormat(
                                                  'd MMM, h:mm a',
                                                  isAr ? 'ar' : 'en',
                                                ).format(ts)
                                              : (context.l10n.unknownLabel);
                                          return isAr
                                              ? 'وضع عدم الاتصال · آخر تحديث: $label'
                                              : 'Offline · Last updated: $label';
                                        }(),
                                        style: TextStyle(
                                          color: secondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Balance Card
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: divider, width: 0.5),
                              ),
                              child: Row(
                                children: [
                                  _buildAccountLogo(
                                    draft,
                                    isDarkMode,
                                    size: 52,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          draft.isCreditCard
                                              ? (isAr
                                                    ? 'الدين المستحق'
                                                    : 'You owe')
                                              : context.l10n.balance,
                                          style: TextStyle(
                                            color: secondary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.baseline,
                                          textBaseline: TextBaseline.alphabetic,
                                          children: isAr
                                              ? [
                                                  Text(
                                                    formattedBalance,
                                                    style: TextStyle(
                                                      color: foreground,
                                                      fontSize: 26,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: -0.5,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    currencySymbol,
                                                    style: TextStyle(
                                                      color: secondary,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ]
                                              : [
                                                  Text(
                                                    currencySymbol,
                                                    style: TextStyle(
                                                      color: secondary,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    formattedBalance,
                                                    style: TextStyle(
                                                      color: foreground,
                                                      fontSize: 26,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: -0.5,
                                                    ),
                                                  ),
                                                ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),

                            // Manage Section
                            sectionTitle(context.l10n.manage),
                            group(manageRows),
                            const SizedBox(height: 22),

                            // Details Section
                            sectionTitle(context.l10n.details),
                            group(detailRows),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),

                    // Floating Glass Close Button
                    PositionedDirectional(
                      top: isGlass ? 16 : 12,
                      start: 16,
                      child: buildGlassCloseButton(),
                    ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
  //#endregion
}

class SmsPhrasesModalSheet extends StatefulWidget {
  final String initialPhrase;
  final bool isDarkMode;
  final bool isAr;
  final bool isGlass;

  const SmsPhrasesModalSheet({super.key, 
    required this.initialPhrase,
    required this.isDarkMode,
    required this.isAr,
    required this.isGlass,
  });

  @override
  State<SmsPhrasesModalSheet> createState() => _SmsPhrasesModalSheetState();
}

class _SmsPhrasesModalSheetState extends State<SmsPhrasesModalSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialPhrase,
  );
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted && _focusNode.canRequestFocus) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final foreground = widget.isDarkMode ? Colors.white : Colors.black;
    final secondary = widget.isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);

    return Directionality(
      textDirection: widget.isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: widget.isGlass ? 16 : 12,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (widget.isGlass)
                    GlassButton(
                      width: 44,
                      height: 44,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: widget.isDarkMode
                          ? LiquidGlassSettings.ios27Dark.copyWith(
                              glassColor: const Color(0x18FFFFFF),
                              frostOpacity: 0.65,
                            )
                          : LiquidGlassSettings.ios27Light.copyWith(
                              glassColor: const Color(0x80F8F8F8),
                              frostOpacity: 0.65,
                            ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(context);
                      },
                      icon: Icon(
                        CupertinoIcons.xmark,
                        size: 20,
                        color: foreground,
                      ),
                    )
                  else
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: foreground),
                    ),
                  Expanded(
                    child: Text(
                      context.l10n.smsPhrases,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: foreground,
                      ),
                    ),
                  ),
                  if (widget.isGlass)
                    GlassButton.custom(
                      width: 44,
                      height: 44,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: widget.isDarkMode
                          ? LiquidGlassSettings.ios27Dark.copyWith(
                              glassColor: const Color(0xE6FFFFFF),
                              frostOpacity: 0.85,
                            )
                          : LiquidGlassSettings.ios27Light.copyWith(
                              glassColor: const Color(0xEB111111),
                              frostOpacity: 0.90,
                            ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(context, _controller.text);
                      },
                      child: Icon(
                        CupertinoIcons.checkmark,
                        size: 20,
                        color: widget.isDarkMode ? Colors.black : Colors.white,
                      ),
                    )
                  else
                    TextButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(context, _controller.text);
                      },
                      child: Text(
                        context.l10n.save,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: foreground,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              AppAdaptiveTextField(
                controller: _controller,
                focusNode: _focusNode,
                autofocus: false,
                minLines: 3,
                maxLines: 5,
                placeholder: context.l10n.phraseToIdentifySms,
              ),
              const SizedBox(height: 10),
              Text(
                context.l10n.phraseToIdentifySms,
                style: TextStyle(fontSize: 12, color: secondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CardNumbersModalSheet extends StatefulWidget {
  final List<String> initialCards;
  final bool isDarkMode;
  final bool isAr;
  final bool isGlass;

  const CardNumbersModalSheet({super.key, 
    required this.initialCards,
    required this.isDarkMode,
    required this.isAr,
    required this.isGlass,
  });

  @override
  State<CardNumbersModalSheet> createState() => _CardNumbersModalSheetState();
}

class _CardNumbersModalSheetState extends State<CardNumbersModalSheet> {
  late final List<String> _cards;
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _cards = List<String>.from(widget.initialCards);
    _inputController.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _inputController.removeListener(_onInputChanged);
    _inputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _addCard() {
    final text = _inputController.text.trim();
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      if (!_cards.contains(digits)) {
        _cards.add(digits);
      }
      _inputController.clear();
    });
  }

  void _removeCard(String card) {
    HapticFeedback.lightImpact();
    setState(() {
      _cards.remove(card);
    });
  }

  void _commitAndDone() {
    final text = _inputController.text.trim();
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.isNotEmpty && !_cards.contains(digits)) {
      _cards.add(digits);
    }
    HapticFeedback.selectionClick();
    Navigator.pop(context, _cards);
  }

  @override
  Widget build(BuildContext context) {
    final foreground = widget.isDarkMode ? Colors.white : Colors.black;
    final secondary = widget.isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);
    final cardBgColor = widget.isDarkMode
        ? const Color(0xFF141418)
        : Colors.white;
    final borderColor = widget.isDarkMode
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);

    return Directionality(
      textDirection: widget.isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: !widget.isGlass
              ? MediaQuery.of(context).viewInsets.bottom
              : 0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Bar: Close / Done
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                widget.isGlass ? 16 : 10,
                16,
                12,
              ),
              child: Row(
                children: [
                  // Close Button
                  if (widget.isGlass)
                    GlassButton(
                      width: 44,
                      height: 44,
                      shape: const LiquidOval(),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: widget.isDarkMode
                          ? LiquidGlassSettings.ios27Dark.copyWith(
                              glassColor: const Color(0x18FFFFFF),
                              frostOpacity: 0.65,
                            )
                          : LiquidGlassSettings.ios27Light.copyWith(
                              glassColor: const Color(0x80F8F8F8),
                              frostOpacity: 0.65,
                            ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(context);
                      },
                      icon: Icon(
                        widget.isAr
                            ? CupertinoIcons.chevron_forward
                            : CupertinoIcons.chevron_back,
                        size: 22,
                        color: widget.isDarkMode
                            ? Colors.white
                            : const Color(0xFF18181B),
                      ),
                    )
                  else
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(21),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: widget.isDarkMode
                                ? const Color(0xFF18181B)
                                : const Color(0xFFF4F4F5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            widget.isAr
                                ? Icons.arrow_forward_rounded
                                : Icons.arrow_back_rounded,
                            size: 20,
                            color: widget.isDarkMode
                                ? Colors.white70
                                : Colors.black87,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(width: 12),

                  // Title
                  Expanded(
                    child: Text(
                      context.l10n.smsNumbers,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: foreground,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Done Button (Monochrome: Black & White Glass on iOS)
                  if (widget.isGlass)
                    GlassButton.custom(
                      height: 40,
                      shape: const LiquidRoundedRectangle(borderRadius: 20),
                      useOwnLayer: true,
                      quality: GlassQuality.premium,
                      settings: widget.isDarkMode
                          ? LiquidGlassSettings.ios27Dark.copyWith(
                              glassColor: const Color(0xE6FFFFFF),
                              frostOpacity: 0.85,
                            )
                          : LiquidGlassSettings.ios27Light.copyWith(
                              glassColor: const Color(0xEB111111),
                              frostOpacity: 0.90,
                            ),
                      onTap: _commitAndDone,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Center(
                          child: Text(
                            context.l10n.done,
                            style: TextStyle(
                              color: widget.isDarkMode
                                  ? const Color(0xFF111111)
                                  : Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _commitAndDone,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: widget.isDarkMode
                                ? Colors.white
                                : Colors.black,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            context.l10n.done,
                            style: TextStyle(
                              color: widget.isDarkMode
                                  ? Colors.black
                                  : Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Scrollable body
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 6,
                  bottom:
                      widget.isGlass &&
                          MediaQuery.of(context).viewInsets.bottom > 0
                      ? MediaQuery.of(context).viewInsets.bottom + 20
                      : 32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Info Card (Monochrome: Black & White)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: widget.isDarkMode
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.black.withValues(alpha: 0.035),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: widget.isDarkMode
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.black.withValues(alpha: 0.07),
                          width: 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                CupertinoIcons.chat_bubble_2_fill,
                                size: 20,
                                color: foreground,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.l10n.forSmsTracking,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: foreground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.l10n.addAnyNumberYourBankShows,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: secondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Added Numbers Chips (Displayed ABOVE the input)
                    if (_cards.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _cards.map((cardNum) {
                          final isAtmCard = cardNum.length == 4;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: widget.isDarkMode
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: borderColor,
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isAtmCard
                                      ? CupertinoIcons.creditcard
                                      : Icons.apartment_rounded,
                                  size: 16,
                                  color: foreground,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isAtmCard ? '.... $cardNum' : cardNum,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: isAtmCard ? 0.8 : 0.4,
                                    color: foreground,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () => _removeCard(cardNum),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color:
                                          (widget.isDarkMode
                                                  ? Colors.white
                                                  : Colors.black)
                                              .withValues(alpha: 0.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 13,
                                      color: foreground,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],

                    const SizedBox(height: 22),

                    // Add Number Section Header (changes to "Add another number" if numbers exist)
                    Text(
                      _cards.isEmpty
                          ? context.l10n.addNumberFromBankTexts
                          : context.l10n.addAnotherNumber,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: foreground,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Input Field + Add Button (Digits Only)
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: cardBgColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: borderColor,
                                width: 1.0,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: CupertinoTextField(
                              controller: _inputController,
                              focusNode: _focusNode,
                              padding: EdgeInsets.zero,
                              decoration: null,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              placeholder: context.l10n.anyNumberFromYourBankS,
                              placeholderStyle: TextStyle(
                                color: secondary.withValues(alpha: 0.6),
                                fontSize: 14,
                              ),
                              style: TextStyle(
                                color: foreground,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                              cursorColor: foreground,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _addCard(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _inputController.text.trim().isNotEmpty
                                ? _addCard
                                : null,
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 150),
                              opacity: _inputController.text.trim().isNotEmpty
                                  ? 1.0
                                  : 0.38,
                              child: Container(
                                height: 48,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.isDarkMode
                                      ? Colors.white
                                      : Colors.black,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  context.l10n.add,
                                  style: TextStyle(
                                    color: widget.isDarkMode
                                        ? Colors.black
                                        : Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Caption
                    Text(
                      context.l10n.typeItExactlyAsYourBank,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w400,
                        color: secondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Normalizes Arabic-Indic and Persian numerals to Western digits, normalizes
/// Arabic decimal separator (٫), and strips thousand commas (,/٬).
String _cleanNumberString(String input) {
  const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  const persianDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  String result = input
      .replaceAll(',', '')
      .replaceAll('\u066C', '') // Arabic thousands separator ٬
      .replaceAll('\u066B', '.'); // Arabic decimal separator ٫
  for (int i = 0; i < 10; i++) {
    result = result.replaceAll(arabicDigits[i], '$i');
    result = result.replaceAll(persianDigits[i], '$i');
  }
  return result;
}

@visibleForTesting
String cleanAmountNumberString(String input) => _cleanNumberString(input);

/// Formats integer digits with thousands separators (e.g. 1000000 -> 1,000,000).
String _formatThousands(String digits) {
  if (digits.isEmpty) return '';
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

typedef _ThousandsSeparatorInputFormatter = ThousandsSeparatorInputFormatter;

/// Formats inputs dynamically with thousand separators (e.g. 1,000,000) while supporting
/// both English and Arabic numerals, decimals, and maintaining accurate cursor positioning.
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  final int maxDigits;

  ThousandsSeparatorInputFormatter({this.maxDigits = 12});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Convert Arabic / Persian numerals to Western digits & strip commas
    final normalized = _cleanNumberString(newValue.text);

    // Validate number structure (optional decimal with digits)
    if (!RegExp(r'^\d*\.?\d*$').hasMatch(normalized)) {
      return oldValue;
    }

    final parts = normalized.split('.');
    final String integerPart = parts[0];
    final String? decimalPart = parts.length > 1 ? parts[1] : null;

    // Check maximum total digits limit
    final totalDigits = integerPart.length + (decimalPart?.length ?? 0);
    if (totalDigits > maxDigits) {
      return oldValue;
    }

    // Format integer part with thousands commas (3,3,3)
    final formattedInt = _formatThousands(integerPart);
    final formattedText = decimalPart != null
        ? '$formattedInt.$decimalPart'
        : formattedInt;

    // Calculate cursor offset accurately based on digits & decimal before cursor
    final selectionEnd = newValue.selection.isValid
        ? newValue.selection.end.clamp(0, newValue.text.length)
        : newValue.text.length;
    final rawTextBeforeCursor = _cleanNumberString(
      newValue.text.substring(0, selectionEnd),
    );
    final digitsBeforeCursor = rawTextBeforeCursor.replaceAll('.', '').length;
    final hasDecimalBeforeCursor = rawTextBeforeCursor.contains('.');

    int newCursorPos;
    if (digitsBeforeCursor == 0 && !hasDecimalBeforeCursor) {
      newCursorPos = 0;
    } else if (hasDecimalBeforeCursor && digitsBeforeCursor == 0) {
      final dotIdx = formattedText.indexOf('.');
      newCursorPos = dotIdx >= 0 ? dotIdx + 1 : formattedText.length;
    } else {
      newCursorPos = formattedText.length;
      int digitCount = 0;
      final dotIdx = formattedText.indexOf('.');
      for (int i = 0; i < formattedText.length; i++) {
        final ch = formattedText[i];
        if (ch == '.') {
          if (hasDecimalBeforeCursor && digitCount >= digitsBeforeCursor) {
            newCursorPos = i + 1;
            break;
          }
          continue;
        }
        if (ch != ',') {
          digitCount++;
        }
        if (digitCount == digitsBeforeCursor &&
            (!hasDecimalBeforeCursor || (dotIdx >= 0 && i >= dotIdx))) {
          newCursorPos = i + 1;
          break;
        }
      }
    }

    newCursorPos = newCursorPos.clamp(0, formattedText.length);

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: newCursorPos),
      composing: TextRange.empty,
    );
  }
}

Widget _buildSegmentTab({
  required String label,
  required bool isSelected,
  required Color activeColor,
  required bool isDarkMode,
  required VoidCallback onTap,
}) {
  return Expanded(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.fastOutSlowIn,
              width: isSelected ? 6.5 : 0,
              height: isSelected ? 6.5 : 0,
              margin: EdgeInsetsDirectional.only(end: isSelected ? 6 : 0),
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
              ),
            ),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? (isDarkMode ? Colors.white : Colors.black)
                    : (isDarkMode ? Colors.grey[500] : Colors.grey[600]),
                letterSpacing: -0.2,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<DateTime?> _showFloatingDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required bool isDarkMode,
  required bool isAr,
  required Color themeColor,
  DateTime? minimumDate,
  DateTime? maximumDate,
}) {
  final selectionColor = isDarkMode ? Colors.white : themeColor;
  final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
  final today = DateUtils.dateOnly(DateTime.now());
  final minD = minimumDate != null
      ? DateUtils.dateOnly(minimumDate)
      : DateTime(2020, 1, 1);
  final rawMax = maximumDate != null ? DateUtils.dateOnly(maximumDate) : today;
  final maxD = rawMax.isBefore(minD) ? minD : rawMax;
  var safeInitialDate = DateUtils.dateOnly(initialDate);
  if (safeInitialDate.isAfter(maxD)) safeInitialDate = maxD;
  if (safeInitialDate.isBefore(minD)) safeInitialDate = minD;

  return showCupertinoCalendarPicker(
    context,
    widgetRenderBox: renderBox,
    initialDate: safeInitialDate,
    minimumDate: minD,
    maximumDate: maxD,
    currentDate: today,
    mainColor: selectionColor,
    barrierColor: Colors.transparent,
    dismissBehaviour: CalendarDismissBehavior.onOusideTapOrDateSelect,
    containerDecoration: CalendarContainerDecoration(
      backgroundColor: isDarkMode ? const Color(0xFF242428) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      backgroundType: CalendarBackgroundType.plainColor,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDarkMode ? 0.35 : 0.08),
          blurRadius: 24,
          spreadRadius: 2,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    headerDecoration: CalendarHeaderDecoration(
      mainColor: selectionColor,
      monthDateStyle: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        color: isDarkMode ? Colors.white : Colors.black,
        letterSpacing: -0.4,
      ),
      monthDateArrowColor: isDarkMode ? Colors.white : Colors.black,
      forwardButtonColor: isDarkMode ? Colors.white : Colors.black,
      backwardButtonColor: isDarkMode ? Colors.white : Colors.black,
    ),
    weekdayDecoration: CalendarWeekdayDecoration(
      textStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: isDarkMode ? Colors.grey[400] : Colors.grey[500],
      ),
    ),
    monthPickerDecoration: CalendarMonthPickerDecoration(
      defaultDayStyle: CalendarMonthPickerDefaultDayStyle(
        textStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: isDarkMode ? Colors.white : Colors.black87,
        ),
      ),
      selectedDayStyle: CalendarMonthPickerSelectedDayStyle(
        backgroundCircleColor: selectionColor,
        textStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: isDarkMode ? Colors.black : Colors.white,
        ),
      ),
      currentDayStyle: CalendarMonthPickerCurrentDayStyle(
        textStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: selectionColor,
        ),
      ),
      selectedCurrentDayStyle: CalendarMonthPickerSelectedCurrentDayStyle(
        backgroundCircleColor: selectionColor,
        textStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: isDarkMode ? Colors.black : Colors.white,
        ),
      ),
      disabledDayStyle: CalendarMonthPickerDisabledDayStyle(
        textStyle: TextStyle(
          fontSize: 18,
          color: isDarkMode ? Colors.grey[700] : Colors.grey[300],
        ),
      ),
    ),
  );
}
//#endregion

//#region Edit Transaction Dialog

class _UnifiedAddTransactionSheet extends StatefulWidget {
  final _HomeTabState? homeState;
  final AccountItem? assetAccount;
  final List<AccountItem>? accountsOverride;
  final String? currencyOverride;
  final bool hideTransferTab;
  final VoiceExpenseResult? prefillFromVoice;
  final TransactionType? initialType;
  final String? initialAccountId;
  final bool initialRecurring;
  final WalletTransaction? editing;
  final bool isGlass;
  final bool isPage;
  final Future<double?> Function(String from, String to)? fetchExchangeRate;
  final Future<void> Function({
    required bool isIncome,
    required double amount,
    required String title,
    required String note,
    required DateTime date,
    required String? financialAccountId,
    required double? exchangeRate,
  })?
  onAssetSubmit;
  final bool isCapitalMode;
  final double? recoverableCapital;
  final Future<void> Function({
    required bool isTopUp,
    required double amount,
    required String title,
    required String note,
    required DateTime date,
    required String? financialAccountId,
    required double? exchangeRate,
    double? newAssetValue,
  })?
  onCapitalSubmit;

  const _UnifiedAddTransactionSheet({
    required this.homeState,
    this.assetAccount,
    this.accountsOverride,
    this.currencyOverride,
    this.hideTransferTab = false,
    this.prefillFromVoice,
    this.initialType,
    this.initialAccountId,
    this.initialRecurring = false,
    this.editing,
    required this.isGlass,
    required this.isPage,
    this.fetchExchangeRate,
    this.onAssetSubmit,
    this.isCapitalMode = false,
    this.recoverableCapital,
    this.onCapitalSubmit,
  });

  @override
  State<_UnifiedAddTransactionSheet> createState() =>
      _UnifiedAddTransactionSheetState();
}

class _UnifiedAddTransactionSheetState
    extends State<_UnifiedAddTransactionSheet> {
  late TransactionType activeType;
  TransactionType? _tabTextActiveType;
  Timer? _tabTextReleaseTimer;
  Timer? _tabTextSettleTimer;
  late String selectedAccountId;
  late String fromAccountId;
  late String toAccountId;

  late final TextEditingController amountController;
  late final TextEditingController titleController;
  late final TextEditingController descriptionController;
  late final TextEditingController exchangeRateController;
  late final TextEditingController convertedAmountController;
  late final TextEditingController categorySearchController;
  late final PageController pageController;

  late final FocusNode amountFocusNode;
  late final FocusNode titleFocusNode;
  late final FocusNode descriptionFocusNode;
  late final FocusNode convertedAmountFocusNode;
  late final FocusNode categorySearchFocusNode;
  bool _allowInitialAmountAutoFocus = true;
  List<CategoryGroup> _sheetGroups = [];
  Map<int, String> _sheetCategoryGroupMap = {};
  final bool _sheetGlassEnabled = false;
  bool _didSeedAssetTitle = false;
  String? _rateFromCurrency;
  String? _rateToCurrency;
  bool _isLoadingRate = false;
  bool _rateUnavailable = false;
  bool _rateManuallyEdited = false;
  double? _manualConversionRate;

  String categorySearchQuery = '';
  String secondaryPageType = 'category';
  String walletPickTarget = 'single';

  int currentPage = 0;
  int? _pressedQuickAmount;
  DateTime selectedDate = DateTime.now();
  int? selectedCategoryId;
  bool isSubmitting = false;
  final Map<int, int> _expenseCategoryUsage = {};
  final Map<int, int> _incomeCategoryUsage = {};
  StreamSubscription<ResourceState<TransactionListResponse>>?
      _categoryUsageSubscription;
  final ValueNotifier<List<String>> _descriptionSuggestions = ValueNotifier([]);
  List<WalletTransaction> _recentDescriptionTransactions = [];
  Timer? _descriptionSearchTimer;
  int _descriptionSearchSeq = 0;
  bool _descriptionSuggestionSelected = false;
  bool _descriptionEditedByUser = false;
  final Map<String, double> _localBalanceOverrides = {};
  List<Category> _standaloneCategories = [];

  double _effectiveWalletBalance(AccountItem acc) =>
      _localBalanceOverrides[acc.id] ?? acc.balance;

  bool _isEligibleTransactionAccount(AccountItem a) {
    if (a.isAll || a.isArchived) return false;
    final editing = widget.editing;
    if (editing != null &&
        (a.id == editing.accountId?.toString() ||
            a.id == editing.toAccountId?.toString())) {
      return true;
    }
    return a.isFinancialAccount &&
        !a.isPortfolio &&
        !a.isCertificate &&
        !a.isSavingsGoal;
  }

  List<AccountItem> get availableAccounts =>
      widget.accountsOverride ??
      (widget.homeState?._accounts
              .where(_isEligibleTransactionAccount)
              .toList() ??
          const []);

  List<AccountItem> get _pickerAccounts => availableAccounts;

  List<Category> get _allCategories {
    final homeCats = widget.homeState?._categories;
    final base = (homeCats != null && homeCats.isNotEmpty)
        ? homeCats
        : _standaloneCategories;
    final editing = widget.editing;
    if (editing?.categoryId != null &&
        !base.any((c) => c.id == editing!.categoryId)) {
      return [
        Category(
          id: editing!.categoryId!,
          nameAr: editing.categoryNameAr ?? 'تصنيف #${editing.categoryId}',
          nameEn: editing.categoryNameEn ?? 'Category #${editing.categoryId}',
        ),
        ...base,
      ];
    }
    return base;
  }

  @override
  void initState() {
    super.initState();
    activeType =
        widget.initialType ??
        (widget.prefillFromVoice != null
            ? (widget.prefillFromVoice!.transactionType == 'Deposit'
                  ? TransactionType.income
                  : TransactionType.expense)
            : TransactionType.expense);

    final accounts = availableAccounts;
    final homeSelectedAccountId = widget.homeState?._selectedAccountId ?? 'all';
    final defaultWalletId = accounts.isNotEmpty
        ? accounts.firstWhere((a) => a.isMain, orElse: () => accounts.first).id
        : (widget.assetAccount != null ? '' : 'cash');
    selectedAccountId =
        widget.initialAccountId != null &&
            accounts.any((a) => a.id == widget.initialAccountId)
        ? widget.initialAccountId!
        : (homeSelectedAccountId != 'all' &&
                  accounts.any((a) => a.id == homeSelectedAccountId)
              ? homeSelectedAccountId
              : defaultWalletId);

    if (widget.homeState == null || widget.homeState!._categories.isEmpty) {
      final repo = CategoryRepository();
      repo.getCachedCategories().then((cats) {
        if (mounted && cats != null) {
          setState(() => _standaloneCategories = cats);
        }
      });
      repo.getAllCategories().then((cats) {
        if (mounted) {
          setState(() => _standaloneCategories = cats);
        }
      }).catchError((Object _) {});
    }

    fromAccountId =
        (activeType == TransactionType.transfer &&
            widget.initialAccountId != null &&
            accounts.any((a) => a.id == widget.initialAccountId))
        ? widget.initialAccountId!
        : (accounts.isNotEmpty ? accounts.first.id : 'cash');

    toAccountId = accounts.length > 1
        ? (accounts
              .firstWhere(
                (a) => a.id != fromAccountId,
                orElse: () => accounts.last,
              )
              .id)
        : (accounts.isNotEmpty ? accounts.first.id : 'bank');

    final voiceAmount = widget.prefillFromVoice?.amount;
    String initialAmountText = '';
    if (voiceAmount != null && voiceAmount > 0) {
      final rawVoiceAmount = voiceAmount == voiceAmount.roundToDouble()
          ? voiceAmount.toInt().toString()
          : voiceAmount.toString();
      final voiceParts = rawVoiceAmount.split('.');
      initialAmountText = voiceParts.length > 1
          ? '${_formatThousands(voiceParts[0])}.${voiceParts[1]}'
          : _formatThousands(voiceParts[0]);
    }
    amountController = TextEditingController(text: initialAmountText);
    titleController = TextEditingController();
    descriptionController = TextEditingController(
      text:
          widget.prefillFromVoice?.title ?? widget.prefillFromVoice?.note ?? '',
    );
    exchangeRateController = TextEditingController();
    convertedAmountController = TextEditingController();
    amountController.addListener(_syncConvertedAmountFromRate);
    exchangeRateController.addListener(_syncConvertedAmountFromRate);
    categorySearchController = TextEditingController();
    pageController = PageController();

    selectedCategoryId = widget.prefillFromVoice?.categoryId;
    selectedDate = widget.prefillFromVoice?.transactionDate ?? DateTime.now();

    amountFocusNode = FocusNode();
    titleFocusNode = FocusNode();
    descriptionFocusNode = FocusNode();
    convertedAmountFocusNode = FocusNode();
    categorySearchFocusNode = FocusNode();
    _loadSheetCategoryGroups();

    if (widget.prefillFromVoice == null && widget.editing == null) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted &&
            _allowInitialAmountAutoFocus &&
            currentPage == 0 &&
            amountFocusNode.canRequestFocus) {
          amountFocusNode.requestFocus();
        }
      });
    }

    // Editing an existing transaction: prefill every field from it.
    final editing = widget.editing;
    if (editing != null) {
      activeType = editing.isDeposit
          ? TransactionType.income
          : TransactionType.expense;
      final rawEditAmount = editing.amount == editing.amount.roundToDouble()
          ? editing.amount.toInt().toString()
          : editing.amount.toString();
      final editParts = rawEditAmount.split('.');
      amountController.text = editParts.length > 1
          ? '${_formatThousands(editParts[0])}.${editParts[1]}'
          : _formatThousands(editParts[0]);
      if (editing.isBalanceAdjustment) {
        final rawDesc = editing.description?.trim() ?? '';
        final rawTitle = editing.title.trim();
        final isDefaultTitle =
            rawTitle.isEmpty ||
            rawTitle.toLowerCase() == 'initial balance' ||
            rawTitle.toLowerCase() == 'balance adjustment' ||
            rawTitle == 'رصيد افتتاحي' ||
            rawTitle == 'تسوية رصيد';
        descriptionController.text =
            rawDesc.isNotEmpty ? rawDesc : (!isDefaultTitle ? rawTitle : '');
      } else {
        // The sheet's text field is the note/description, not the title.
        descriptionController.text = editing.description?.trim() ?? '';
      }
      selectedCategoryId = editing.categoryId ?? selectedCategoryId;
      selectedDate = editing.transactionDate.toLocal();
      final editableAccountId = editing.isBalanceAdjustment
          ? (editing.toAccountId ?? editing.accountId)
          : editing.accountId;
      if (editableAccountId != null) {
        selectedAccountId = editableAccountId.toString();
      }
    }
    _tabTextActiveType = activeType;

    _setCategoryUsage(widget.homeState?._homeData?.recentTransactions ?? []);
    _recentDescriptionTransactions =
        widget.homeState?._homeData?.recentTransactions ?? [];
    _loadCategoryUsage();
  }

  List<String> _matchingDescriptions(
    String query,
    Iterable<WalletTransaction> transactions,
  ) {
    final matches = <String>[];
    final seen = <String>{};
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return matches;
    for (final transaction in transactions) {
      if (transaction.id == widget.editing?.id) continue;
      final description = transaction.description?.trim() ?? '';
      final normalized = description.toLowerCase();
      if (description.isEmpty ||
          !normalized.contains(needle) ||
          !seen.add(normalized)) {
        continue;
      }
      matches.add(description);
      if (matches.length == 6) break;
    }
    return matches;
  }

  void _onDescriptionChanged(String value) {
    _descriptionEditedByUser = true;
    _descriptionSuggestionSelected = false;
    final seq = ++_descriptionSearchSeq;
    _descriptionSearchTimer?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      _descriptionSuggestions.value = [];
      return;
    }
    _descriptionSuggestions.value =
        _matchingDescriptions(query, _recentDescriptionTransactions);
    final expectedUser = WalletCacheService.resolveCurrentUserScope();
    _descriptionSearchTimer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final repository = widget.homeState?._walletRepository ?? WalletRepository();
        final result = await repository.getTransactions(
          pageSize: 50,
          searchQuery: query,
          priority: RequestPriority.low,
        );
        if (!mounted ||
            seq != _descriptionSearchSeq ||
            _descriptionSuggestionSelected ||
            WalletCacheService.resolveCurrentUserScope() != expectedUser) {
          return;
        }
        _descriptionSuggestions.value = _matchingDescriptions(
          query,
          [..._recentDescriptionTransactions, ...result.transactions],
        );
      } catch (_) {
        // Keep locally cached matches when search is unavailable.
      }
    });
  }

  Widget _buildDescriptionSuggestions(bool isIOSSheet, bool isDarkMode, String fontFamily) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: _descriptionSuggestions,
      builder: (context, suggestions, _) {
        if (suggestions.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 9),
          child: SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: suggestions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (context, index) {
                final suggestion = suggestions[index];
                return ActionChip(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _descriptionSuggestionSelected = true;
                    ++_descriptionSearchSeq;
                    _descriptionSearchTimer?.cancel();
                    descriptionController.value = TextEditingValue(
                      text: suggestion,
                      selection: TextSelection.collapsed(offset: suggestion.length),
                    );
                    _descriptionSuggestions.value = [];
                  },
                  label: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.65,
                    ),
                    child: Text(
                      suggestion,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: isDarkMode ? Colors.white : const Color(0xFF1C1C1E),
                      ),
                    ),
                  ),
                  backgroundColor: isIOSSheet
                      ? (isDarkMode ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA))
                      : (isDarkMode ? const Color(0xFF2C2C34) : const Color(0xFFF0F0F3)),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _setCategoryUsage(List<WalletTransaction> transactions) {
    final expense = <int, int>{};
    final income = <int, int>{};
    for (final transaction in transactions) {
      final id = transaction.categoryId;
      if (id == null || transaction.isBalanceAdjustment) continue;
      final counts = transaction.isWithdrawal
          ? expense
          : transaction.isDeposit
              ? income
              : null;
      if (counts != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    _expenseCategoryUsage
      ..clear()
      ..addAll(expense);
    _incomeCategoryUsage
      ..clear()
      ..addAll(income);
  }

  void _loadCategoryUsage() {
    final expectedUser = WalletCacheService.resolveCurrentUserScope();
    final repository = widget.homeState?._walletRepository ?? WalletRepository();
    _categoryUsageSubscription = repository
        .loadTransactionsSwr(pageSize: 100, priority: RequestPriority.low)
        .listen((state) {
          if (!mounted || state.data == null ||
              WalletCacheService.resolveCurrentUserScope() != expectedUser) {
            return;
          }
          setState(() => _setCategoryUsage(state.data!.transactions));
          _recentDescriptionTransactions = state.data!.transactions;
          if (!_descriptionSuggestionSelected &&
              (widget.editing == null || _descriptionEditedByUser) &&
              descriptionController.text.isNotEmpty) {
            _descriptionSuggestions.value = _matchingDescriptions(
              descriptionController.text,
              _recentDescriptionTransactions,
            );
          }
        }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _categoryUsageSubscription?.cancel();
    _descriptionSearchTimer?.cancel();
    _descriptionSuggestions.dispose();
    _tabTextReleaseTimer?.cancel();
    _tabTextSettleTimer?.cancel();
    amountFocusNode.dispose();
    titleFocusNode.dispose();
    descriptionFocusNode.dispose();
    convertedAmountFocusNode.dispose();
    categorySearchFocusNode.dispose();
    amountController.dispose();
    titleController.dispose();
    descriptionController.dispose();
    exchangeRateController.dispose();
    convertedAmountController.dispose();
    categorySearchController.dispose();
    pageController.dispose();
    super.dispose();
  }

  Future<void> _loadSheetCategoryGroups() async {
    try {
      final groups = await CategoryGroupService.getGroups();
      final map = await CategoryGroupService.getCategoryGroupMappings();
      if (!mounted) return;
      setState(() {
        _sheetGroups = groups;
        _sheetCategoryGroupMap = map;
      });
    } catch (_) {}
  }

  String _formatRateForInput(double rate) {
    final fixed = rate >= 10
        ? rate.toStringAsFixed(6)
        : (rate >= 1 ? rate.toStringAsFixed(6) : rate.toStringAsFixed(8));
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  void _syncConvertedAmountFromRate() {
    final sourceAmount = double.tryParse(
      _cleanNumberString(amountController.text),
    );
    final marketRate = double.tryParse(
      _cleanNumberString(exchangeRateController.text),
    );
    final rate = _manualConversionRate ?? marketRate;
    final next =
        sourceAmount != null && sourceAmount > 0 && rate != null && rate > 0
        ? MoneyFormatter.formatForInput(sourceAmount * rate)
        : '';
    if (convertedAmountController.text != next) {
      convertedAmountController.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }
  }

  void _ensureExchangeRateSynced({
    required String sourceCurrency,
    required String targetCurrency,
    required bool hasWallet,
  }) {
    final from = sourceCurrency.trim().toUpperCase();
    final to = targetCurrency.trim().toUpperCase();
    if (!hasWallet || from.isEmpty || to.isEmpty || from == to) {
      if (_rateFromCurrency != null ||
          _rateToCurrency != null ||
          _isLoadingRate ||
          _rateUnavailable) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _rateFromCurrency = null;
            _rateToCurrency = null;
            _isLoadingRate = false;
            _rateUnavailable = false;
            _rateManuallyEdited = false;
            _manualConversionRate = null;
            exchangeRateController.clear();
            convertedAmountController.clear();
          });
        });
      }
      return;
    }

    if (_rateFromCurrency == from && _rateToCurrency == to) return;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() {
        _rateFromCurrency = from;
        _rateToCurrency = to;
        _isLoadingRate = true;
        _rateUnavailable = false;
        _rateManuallyEdited = false;
        _manualConversionRate = null;
        exchangeRateController.clear();
        convertedAmountController.clear();
      });

      final fetcher =
          widget.fetchExchangeRate ?? AccountRepository().getExchangeRate;
      final fetched = await fetcher(from, to);
      if (!mounted || _rateFromCurrency != from || _rateToCurrency != to) {
        return;
      }
      setState(() {
        _isLoadingRate = false;
        if (fetched != null && fetched > 0) {
          if (!_rateManuallyEdited) {
            exchangeRateController.text = _formatRateForInput(fetched);
          }
          _rateUnavailable = false;
        } else {
          _rateUnavailable = true;
        }
      });
    });
  }

  String _defaultAssetTitle(BuildContext ctx, bool isIncome) {
    if (widget.isCapitalMode) {
      return isIncome
          ? ctx.l10n.topUpLabel
          : ctx.l10n.withdrawCapitalShort;
    }
    final cat = widget.assetAccount?.propertyCategory?.toLowerCase();
    if (isIncome) {
      return cat == 'apartment'
          ? ctx.l10n.rentalIncome
          : (cat == 'car' ? ctx.l10n.operatingIncome : ctx.l10n.revenue);
    }
    return cat == 'apartment'
        ? ctx.l10n.propertyMaintenance
        : (cat == 'car'
              ? ctx.l10n.carMaintenanceGas
              : ctx.l10n.operatingExpense);
  }

  List<String> _assetTitleSuggestions(
    BuildContext ctx,
    String? propertyCategory,
    bool isIncome,
  ) {
    final cat = (propertyCategory ?? '').toLowerCase();
    if (cat == 'car') {
      return isIncome
          ? [
              ctx.l10n.rentalIncome,
              ctx.l10n.suggestionRideShare,
              ctx.l10n.operatingIncome,
            ]
          : [
              ctx.l10n.suggestionFuel,
              ctx.l10n.suggestionMaintenance,
              ctx.l10n.suggestionCarWash,
              ctx.l10n.suggestionInsurance,
              ctx.l10n.suggestionParking,
            ];
    }
    if (cat == 'apartment') {
      return isIncome
          ? [ctx.l10n.suggestionMonthlyRent, ctx.l10n.rentalIncome]
          : [
              ctx.l10n.suggestionMaintenance,
              ctx.l10n.suggestionUtilities,
              ctx.l10n.suggestionInsurance,
            ];
    }
    return isIncome
        ? [ctx.l10n.suggestionSales, ctx.l10n.revenue, ctx.l10n.operatingIncome]
        : [
            ctx.l10n.operatingExpense,
            ctx.l10n.suggestionSupplies,
            ctx.l10n.suggestionMaintenance,
          ];
  }

  void _syncAssetTitleForType(TransactionType nextType) {
    // Keep the title field empty unless the user types or picks a suggestion.
  }

  void _selectGlassTab(TransactionType nextType) {
    if (nextType == activeType) return;
    _tabTextReleaseTimer?.cancel();
    _tabTextSettleTimer?.cancel();
    final previousType = activeType;
    setState(() {
      activeType = nextType;
      _tabTextActiveType = previousType;
      _syncAssetTitleForType(nextType);
    });
    _tabTextReleaseTimer = Timer(const Duration(milliseconds: 80), () {
      if (mounted) setState(() => _tabTextActiveType = null);
    });
    _tabTextSettleTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _tabTextActiveType = nextType);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isIOSSheet = widget.isGlass;
    final isGlass = _sheetGlassEnabled;
    final isPage = widget.isPage;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    Color iosSystemColor(CupertinoDynamicColor color) {
      final highContrast = MediaQuery.highContrastOf(context);
      final elevated = isIOSSheet ||
          CupertinoUserInterfaceLevel.maybeOf(context) ==
              CupertinoUserInterfaceLevelData.elevated;
      if (elevated) {
        if (isDarkMode) {
          return highContrast
              ? color.darkHighContrastElevatedColor
              : color.darkElevatedColor;
        }
        return highContrast
            ? color.highContrastElevatedColor
            : color.elevatedColor;
      }
      if (isDarkMode) {
        return highContrast ? color.darkHighContrastColor : color.darkColor;
      }
      return highContrast ? color.highContrastColor : color.color;
    }
    final iosGroupedBackground =
        iosSystemColor(CupertinoColors.systemGroupedBackground);
    final iosCardBackground =
        iosSystemColor(CupertinoColors.secondarySystemGroupedBackground);
    final iosInsetBackground =
        iosSystemColor(CupertinoColors.tertiarySystemGroupedBackground);
    final iosSeparatorColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);

    void returnToPage0() {
      _allowInitialAmountAutoFocus = false;
      amountFocusNode.canRequestFocus = false;
      descriptionFocusNode.canRequestFocus = false;
      amountFocusNode.unfocus();
      descriptionFocusNode.unfocus();
      FocusScope.of(context).unfocus();
      pageController
          .animateToPage(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          )
          .then((_) {
            if (!mounted) return;
            amountFocusNode.canRequestFocus = true;
            descriptionFocusNode.canRequestFocus = true;
          });
    }

    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final inputFontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily ??
        (isAr ? 'Cairo' : 'Inter');
    final currencySymbol =
        currencySymbols[widget.currencyOverride ??
            widget.homeState?._currencyCode ??
            'EGP'] ??
        'E£';

    final isIncome = activeType == TransactionType.income;
    final isExpense = activeType == TransactionType.expense;
    final isTransfer = activeType == TransactionType.transfer;
    final isAdjustment = widget.editing?.isBalanceAdjustment == true;

    Widget tabLabel(String label, TransactionType type) {
      final isOnIndicator = _tabTextActiveType == type;
      return Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: isOnIndicator ? 14.5 : 14,
          fontWeight: isOnIndicator ? FontWeight.w700 : FontWeight.w500,
          color: isOnIndicator
              ? (isDarkMode ? Colors.black : Colors.white)
              : (isDarkMode ? Colors.white : Colors.black),
        ),
      );
    }

    // All active categories are shown regardless of transaction type
    // (vanilla categories — a "Salary" category can be used for expenses too).
    final filteredCategories = _allCategories.where((c) => c.isActive).toList();

    final Color themeColor = isIncome
        ? const Color(0xFF10B981)
        : (isExpense ? const Color(0xFFF43F5E) : const Color(0xFF3B82F6));
    final Color amountAccent = isIncome
        ? (isDarkMode ? const Color(0xFF72C4A7) : const Color(0xFF23836B))
        : isExpense
        ? (isDarkMode ? const Color(0xFFE78A92) : const Color(0xFFB55460))
        : (isDarkMode ? const Color(0xFF8FB4E0) : const Color(0xFF4C76AC));
    final Color neutralColor = isDarkMode ? Colors.white : Colors.black;

    Future<double?> openSetBalanceForWallet(AccountItem wallet) {
      final isDarkMode = Theme.of(context).brightness == Brightness.dark;
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      final effectiveWallet = wallet.copyWith(
        balance: _effectiveWalletBalance(wallet),
      );
      if (widget.homeState != null) {
        return widget.homeState!._showAdjustBalanceModal(
          effectiveWallet,
          isDarkMode,
          isAr,
        );
      }
      return HomeTab.showAdjustBalanceSheet(
        context,
        account: effectiveWallet,
        onSave: (newBal) => AccountRepository().updateAccount(
          effectiveWallet.copyWith(balance: newBal),
        ),
      );
    }

    Future<void> showInsufficientBalanceAlert(
      AccountItem wallet,
      double neededAmount,
    ) async {
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      final fmt = NumberFormat('#,##0.##', 'en_US');
      final sym = getCurrencySymbol(wallet.currency, isAr: isAr);
      final currentBal = _effectiveWalletBalance(wallet);
      final balStr = isAr
          ? '${fmt.format(currentBal)} $sym'
          : '$sym ${fmt.format(currentBal)}';
      final needStr = isAr
          ? '${fmt.format(neededAmount)} $sym'
          : '$sym ${fmt.format(neededAmount)}';

      var shouldSetBalance = false;
      if (Platform.isIOS) {
        await NeoAlertDialog.show(
          context: context,
          title: context.l10n.insufficientBalanceTitle,
          message: context.l10n.insufficientBalanceMessage(
            wallet.name,
            balStr,
            needStr,
          ),
          actions: [
            NeoDialogAction(
              title: context.l10n.cancel,
              role: NeoDialogActionRole.cancel,
              onPressed: () {},
            ),
            NeoDialogAction(
              title: context.l10n.setBalance,
              role: NeoDialogActionRole.standard,
              onPressed: () {
                shouldSetBalance = true;
              },
            ),
          ],
        );
      } else {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        final res = await showDialog<bool>(
          context: context,
          builder: (dlgCtx) => AlertDialog(
            backgroundColor: isDarkMode
                ? const Color(0xFF1C1C22)
                : Colors.white,
            title: Text(context.l10n.insufficientBalanceTitle),
            content: Text(
              context.l10n.insufficientBalanceMessage(
                wallet.name,
                balStr,
                needStr,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx, false),
                child: Text(context.l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx, true),
                child: Text(
                  context.l10n.setBalance,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
        shouldSetBalance = res == true;
      }

      if (shouldSetBalance && mounted) {
        final nextBal = await openSetBalanceForWallet(wallet);
        if (nextBal != null && mounted) {
          setState(() {
            _localBalanceOverrides[wallet.id] = nextBal;
          });
        }
      }
    }

    Future<void> submitTransaction() async {
      final normalized = _cleanNumberString(amountController.text);
      final amount = double.tryParse(normalized);
      if (amount == null || amount <= 0) {
        MessageService.showErrorAlert(
          context: context,
          message: context.l10n.enterValidAmount,
        );
        return;
      }

      if (isAdjustment) {
        final original = widget.editing!;
        final note = descriptionController.text.trim();
        final effectiveTitle = note.isNotEmpty ? note : original.title;
        if (widget.homeState?._isOffline == true) {
          MessageService.showErrorAlert(
            context: context,
            message: OfflineSessionService.formatOfflineMutationError(isAr),
          );
          return;
        }
        setState(() => isSubmitting = true);
        try {
          final repository =
              widget.homeState?._walletRepository ?? WalletRepository();
          await repository.updateBalanceAdjustmentMetadata(
            original,
            title: effectiveTitle,
            description: note,
            transactionDate: selectedDate,
          );
          if (context.mounted) Navigator.pop(context);
        } catch (error) {
          if (context.mounted) {
            MessageService.showErrorAlert(
              context: context,
              message: error.toString().replaceFirst('Exception: ', ''),
            );
          }
        } finally {
          if (mounted) setState(() => isSubmitting = false);
        }
        return;
      }

      if (widget.onAssetSubmit != null || widget.onCapitalSubmit != null) {
        final hasSelectedWallet =
            selectedAccountId.isNotEmpty &&
            availableAccounts.any((a) => a.id == selectedAccountId);
        if (!hasSelectedWallet) {
          MessageService.showErrorAlert(
            context: context,
            message: context.l10n.pleaseSelectFinancialWalletFirst,
          );
          return;
        }
        final chosenWallet = availableAccounts.firstWhere(
          (a) => a.id == selectedAccountId,
        );
        final assetCurr = (widget.assetAccount?.currency ?? '')
            .trim()
            .toUpperCase();
        final walletCurr = chosenWallet.currency.trim().toUpperCase();
        final flowsFromAsset = widget.isCapitalMode ? !isIncome : isIncome;
        double assetAmount = amount;
        double? submitExchangeRate;
        if (assetCurr.isNotEmpty &&
            walletCurr.isNotEmpty &&
            assetCurr != walletCurr) {
          final convertedAmount = double.tryParse(
            _cleanNumberString(convertedAmountController.text),
          );
          if (convertedAmount == null || convertedAmount <= 0) {
            MessageService.showErrorAlert(
              context: context,
              message: context.l10n.pleaseEnterValidConvertedAmount,
            );
            return;
          }
          if (flowsFromAsset) {
            submitExchangeRate = convertedAmount / amount;
          } else {
            assetAmount = convertedAmount;
            submitExchangeRate = amount / convertedAmount;
          }
        }
        if (!flowsFromAsset && amount > _effectiveWalletBalance(chosenWallet)) {
          await showInsufficientBalanceAlert(chosenWallet, amount);
          return;
        }

        if (widget.isCapitalMode && !isIncome && widget.assetAccount != null) {
          final assetAcc = widget.assetAccount!;
          final effectiveRecoverable = math.max(
            0.0,
            widget.recoverableCapital ??
                assetAcc.totalInvestedAmount ??
                (assetAcc.hasExplicitPurchasePrice
                    ? (assetAcc.purchasePrice ?? 0.0)
                    : 0.0),
          );
          final currentNetWorthCap = math.max(
            0.0,
            assetAcc.balance + assetAcc.pendingCapitalAdjustment,
          );
          final maxWithdrawable = math.min(
            effectiveRecoverable,
            math.min(math.max(0.0, assetAcc.balance), currentNetWorthCap),
          );
          if (assetAmount > maxWithdrawable) {
            final isAr = Localizations.localeOf(context).languageCode == 'ar';
            MessageService.showErrorAlert(
              context: context,
              message: isAr
                  ? 'المبلغ يتجاوز الحد القابل للسحب (${NumberFormat('#,##0.##', 'en_US').format(maxWithdrawable)} $assetCurr)'
                  : 'Amount exceeds withdrawable limit (${NumberFormat('#,##0.##', 'en_US').format(maxWithdrawable)} $assetCurr)',
            );
            return;
          }
        }

        setState(() => isSubmitting = true);
        try {
          final trimmedTitle = titleController.text.trim();
          if (widget.isCapitalMode && widget.onCapitalSubmit != null) {
            await widget.onCapitalSubmit!(
              isTopUp: isIncome,
              amount: assetAmount,
              title: trimmedTitle.isNotEmpty
                  ? trimmedTitle
                  : _defaultAssetTitle(context, isIncome),
              note: descriptionController.text.trim(),
              date: selectedDate,
              financialAccountId: selectedAccountId,
              exchangeRate: submitExchangeRate,
            );
          } else if (widget.onAssetSubmit != null) {
            await widget.onAssetSubmit!(
              isIncome: isIncome,
              amount: assetAmount,
              title: trimmedTitle.isNotEmpty
                  ? trimmedTitle
                  : _defaultAssetTitle(context, isIncome),
              note: descriptionController.text.trim(),
              date: selectedDate,
              financialAccountId: selectedAccountId,
              exchangeRate: submitExchangeRate,
            );
          }
          if (context.mounted) Navigator.pop(context);
        } catch (e) {
          if (context.mounted) {
            MessageService.showErrorAlert(
              context: context,
              message: e.toString().replaceFirst('Exception: ', ''),
            );
          }
        } finally {
          if (mounted) setState(() => isSubmitting = false);
        }
        return;
      }

      if (isTransfer) {
        if (fromAccountId == toAccountId) {
          MessageService.showErrorAlert(
            context: context,
            message: context.l10n.cannotTransferToSameAccount,
          );
          return;
        }
        final source = availableAccounts
            .where((account) => account.id == fromAccountId)
            .firstOrNull;
        final destination = availableAccounts
            .where((account) => account.id == toAccountId)
            .firstOrNull;
        if (source == null || destination == null) {
          MessageService.showErrorAlert(
            context: context,
            message: Localizations.localeOf(context).languageCode == 'ar'
                ? 'اختار حساب المصدر وحساب الاستلام.'
                : 'Choose a source and destination account.',
          );
          return;
        }
        if (source.isCreditCard) {
          final availableCredit = source.creditLimit == null
              ? null
              : math.max(0.0, source.creditLimit! - _effectiveWalletBalance(source));
          if (availableCredit != null && amount > availableCredit) {
            MessageService.showErrorAlert(
              context: context,
              message: Localizations.localeOf(context).languageCode == 'ar'
                  ? 'المتاح للتحويل من البطاقة ${MoneyFormatter.format(availableCredit)} ${source.currency} فقط.'
                  : 'Only ${MoneyFormatter.format(availableCredit)} ${source.currency} is available to transfer from this card.',
            );
            return;
          }
        } else if (amount > _effectiveWalletBalance(source)) {
          await showInsufficientBalanceAlert(source, amount);
          return;
        }
        setState(() => isSubmitting = true);
        try {
          final fromId = int.tryParse(fromAccountId);
          final toId = int.tryParse(toAccountId);
          if (fromId == null || toId == null || widget.homeState == null) {
            throw StateError('A valid source and destination account are required.');
          }
          await widget.homeState!._walletRepository.transferFunds(
            fromAccountId: fromId,
            toAccountId: toId,
            amount: amount,
            notes: descriptionController.text.trim().isNotEmpty
                ? descriptionController.text.trim()
                : null,
          );
          await widget.homeState!._loadHomeData();
          if (!context.mounted) return;
          Navigator.pop(context);
          MessageService.showSuccess(
            context: context,
            message: context.l10n.transferCompleted,
          );
        } catch (e) {
          if (!context.mounted) return;
          MessageService.showErrorAlert(
            context: context,
            message: e.toString(),
          );
        } finally {
          if (mounted) setState(() => isSubmitting = false);
        }
        return;
      }

      final isEditingTransfer =
          widget.editing != null &&
          widget.editing!.type.toLowerCase() == 'transfer';
      if (!isEditingTransfer && selectedCategoryId == null) {
        MessageService.showErrorAlert(
          context: context,
          message: context.l10n.selectCategory,
        );
        return;
      }

      if (!isIncome && widget.editing == null && selectedAccountId.isNotEmpty) {
        final walletMatch = availableAccounts.where(
          (a) => a.id == selectedAccountId,
        );
        if (walletMatch.isNotEmpty) {
          final chosenWallet = walletMatch.first;
          final availableCredit = chosenWallet.creditLimit == null
              ? null
              : math.max(
                  0.0,
                  chosenWallet.creditLimit! -
                      _effectiveWalletBalance(chosenWallet),
                );
          if (chosenWallet.isCreditCard &&
              availableCredit != null &&
              amount > availableCredit) {
            final isAr = Localizations.localeOf(context).languageCode == 'ar';
            final available = MoneyFormatter.format(availableCredit);
            MessageService.showErrorAlert(
              context: context,
              message: isAr
                  ? 'المتاح للصرف من البطاقة $available ${chosenWallet.currency} فقط. اختر مبلغًا أقل أو سدّد جزءًا من المديونية أولًا.'
                  : 'Only $available ${chosenWallet.currency} is available to spend on this card. Enter a smaller amount or pay down the card first.',
            );
            return;
          }
          if (!chosenWallet.isCreditCard &&
              amount > _effectiveWalletBalance(chosenWallet)) {
            await showInsufficientBalanceAlert(chosenWallet, amount);
            return;
          }
        }
      }

      final editingTx = widget.editing;
      final accId = int.tryParse(selectedAccountId);
      final selectedAcc = availableAccounts
          .where((a) => a.id == selectedAccountId)
          .firstOrNull;
      if (isIncome &&
          editingTx == null &&
          selectedAcc?.isCreditCard == true &&
          amount > selectedAcc!.balance) {
        MessageService.showErrorAlert(
          context: context,
          message: Localizations.localeOf(context).languageCode == 'ar'
              ? 'المديونية الحالية على البطاقة ${MoneyFormatter.format(selectedAcc.balance)} ${selectedAcc.currency}. لا يمكنك سداد أكثر منها، والسداد لا يرفع حد البطاقة. استخدم «سداد البطاقة» لتسجيل السداد.'
              : 'This card currently owes ${MoneyFormatter.format(selectedAcc.balance)} ${selectedAcc.currency}. You cannot pay more than the amount owed, and a payment does not raise the card limit. Use Pay card to record the payment.',
        );
        return;
      }
      if (widget.homeState?._isOffline == true) {
        if (!context.mounted) return;
        MessageService.showErrorAlert(
          context: context,
          message: OfflineSessionService.formatOfflineMutationError(
            Localizations.localeOf(context).languageCode == 'ar',
          ),
        );
        return;
      }
      setState(() => isSubmitting = true);
      bool shouldPop = false;
      try {
        if (editingTx != null) {
          final repaymentCardAmt = editingTx.isCreditCardRepayment
              ? editingTx.computeRepaymentCardAmount(amount)
              : editingTx.destinationAmount;
          await widget.homeState!._walletRepository.updateTransaction(
            editingTx.id,
            title: editingTx.title,
            description: descriptionController.text,
            amount: amount,
            type: isEditingTransfer
                ? editingTx.type
                : (isIncome ? 'Deposit' : 'Withdrawal'),
            categoryId: isEditingTransfer
                ? editingTx.categoryId
                : selectedCategoryId,
            accountId: isEditingTransfer ? editingTx.accountId : accId,
            toAccountId: isEditingTransfer ? editingTx.toAccountId : null,
            currency: isEditingTransfer
                ? editingTx.currency
                : selectedAcc?.currency,
            exchangeRate: isEditingTransfer ? editingTx.exchangeRate : null,
            destinationAmount: isEditingTransfer ? repaymentCardAmt : null,
            tags: editingTx.tags,
            transactionDate: selectedDate,
            isRecurring: editingTx.isRecurring,
            recurringInterval: editingTx.recurringInterval,
            previousAccountId: editingTx.accountId,
            previousToAccountId: editingTx.toAccountId,
            previousTransactionDate: editingTx.transactionDate,
          );
        } else {
          await widget.homeState!._walletRepository.addTransaction(
            voiceAnalysisId: widget.prefillFromVoice?.analysisId,
            title: descriptionController.text.trim().isNotEmpty
                ? descriptionController.text.trim()
                : null,
            description: descriptionController.text,
            amount: amount,
            type: isIncome ? 'Deposit' : 'Withdrawal',
            categoryId: selectedCategoryId!,
            accountId: accId,
            currency: selectedAcc?.currency,
            transactionDate: selectedDate,
            isRecurring: widget.initialRecurring,
            recurringInterval: widget.initialRecurring ? 'monthly' : null,
          );
        }
        shouldPop = true;
        if (!context.mounted) return;
        MessageService.showSuccess(
          context: context,
          message: editingTx != null
              ? context.l10n.transactionUpdatedSuccess
              : (isIncome
                    ? context.l10n.depositAddedSuccess
                    : context.l10n.withdrawalAddedSuccess),
        );
      } catch (e) {
        if (!context.mounted) return;
        MessageService.showErrorAlert(
          context: context,
          message: editingTx != null
              ? context.l10n.failedToUpdateTransaction(e.toString())
              : context.l10n.failedToAddTransaction(e.toString()),
        );
      } finally {
        if (shouldPop) {
          if (context.mounted) Navigator.pop(context);
        } else {
          setState(() => isSubmitting = false);
        }
      }
    }

    Future<void> showAddCategoryDialog() async {
      await CategoriesManagementScreen.showAddCategoryModal(
        context: context,
        isDarkMode: isDarkMode,
        onSaveWithGroup: (name, iconIndex, groupId, sheetContext) async {
          final trimmedName = name.trim();
          if (trimmedName.isEmpty) {
            MessageService.showWarning(
              context: context,
              message: context.l10n.pleaseEnterCategoryName,
            );
            return;
          }

          if (widget.homeState?._isOffline == true) {
            if (context.mounted) {
              MessageService.showError(
                context: context,
                message: OfflineSessionService.formatOfflineMutationError(isAr),
              );
            }
            return;
          }

          Category newCat;
          try {
            final repo = CategoryRepository();
            newCat = await repo.createCategory(trimmedName, trimmedName);
          } catch (e) {
            if (context.mounted) {
              MessageService.showError(
                context: context,
                message: e.toString().replaceFirst('Exception: ', ''),
              );
            }
            return;
          }

          if (groupId != null) {
            await CategoryGroupService.assignCategoryToGroup(newCat.id, groupId);
            await _loadSheetCategoryGroups();
          }

          if (iconIndex >= 0 &&
              iconIndex <
                  CategoriesManagementScreen.availableCategoryIcons.length) {
            CategoryIconHelper.setCustomIcon(
              newCat.id,
              CategoriesManagementScreen.availableCategoryIcons[iconIndex],
            );
          }

          if (sheetContext.mounted) {
            Navigator.pop(sheetContext);
          }
          if (!context.mounted) return;

          setState(() {
            if (widget.homeState != null) {
              if (!widget.homeState!._categories.any(
                (c) => c.id == newCat.id,
              )) {
                widget.homeState!._categories = [
                  newCat,
                  ...widget.homeState!._categories,
                ];
              }
            } else if (!_standaloneCategories.any((c) => c.id == newCat.id)) {
              _standaloneCategories = [newCat, ..._standaloneCategories];
            }
            selectedCategoryId = newCat.id;
            categorySearchQuery = '';
            categorySearchController.clear();
          });

          returnToPage0();

          MessageService.showSuccess(
            context: context,
            message: context.l10n.categoryAddedSuccess,
          );
        },
      );
    }

    final screenHeight = MediaQuery.sizeOf(context).height;
    final assetAcc = widget.assetAccount;
    final isAssetOperatingMode = assetAcc != null;
    if (isAssetOperatingMode && !_didSeedAssetTitle) {
      _didSeedAssetTitle = true;
    }

    final hasValidSelectedWallet =
        selectedAccountId.isNotEmpty &&
        availableAccounts.any((a) => a.id == selectedAccountId);
    final selectedAccount = availableAccounts.firstWhere(
      (a) => a.id == selectedAccountId,
      orElse: () => availableAccounts.isNotEmpty
          ? availableAccounts.first
          : AccountItem(
              id: '',
              name: context.l10n.selectWallet,
              type: 'cash',
              balance: 0,
              income: 0,
              expense: 0,
              icon: Icons.account_balance_wallet_rounded,
            ),
    );
    final flowsFromAsset = widget.isCapitalMode ? !isIncome : isIncome;
    final sourceCurrency = isAdjustment
        ? widget.editing!.currency
        : isAssetOperatingMode
        ? (flowsFromAsset ? assetAcc.currency : selectedAccount.currency)
        : (widget.currencyOverride ?? widget.homeState?._currencyCode ?? 'EGP');
    final sourceCurrencySymbol =
        currencySymbols[sourceCurrency] ?? sourceCurrency;
    if (isAssetOperatingMode) {
      _ensureExchangeRateSynced(
        sourceCurrency: sourceCurrency,
        targetCurrency: flowsFromAsset
            ? selectedAccount.currency
            : assetAcc.currency,
        hasWallet: hasValidSelectedWallet,
      );
    }

    final selectedCategory = selectedCategoryId != null
        ? filteredCategories
              .where((c) => c.id == selectedCategoryId)
              .firstOrNull
        : null;
    final catName = selectedCategory != null
        ? (isAr ? selectedCategory.nameAr : selectedCategory.nameEn)
        : (context.l10n.selectCategory2);

    final fromAccount = availableAccounts.firstWhere(
      (a) => a.id == fromAccountId,
      orElse: () => selectedAccount,
    );

    final toAccount = availableAccounts.firstWhere(
      (a) => a.id == toAccountId,
      orElse: () =>
          availableAccounts.length > 1 ? availableAccounts[1] : selectedAccount,
    );

    void openWalletPicker(String target) {
      _allowInitialAmountAutoFocus = false;
      amountFocusNode.unfocus();
      descriptionFocusNode.unfocus();
      FocusScope.of(context).unfocus();
      HapticFeedback.selectionClick();
      setState(() {
        secondaryPageType = 'wallet';
        walletPickTarget = target;
      });
      pageController.animateToPage(
        1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
      );
    }

    Widget buildCategoryGroup(List<Category> categories) {
      if (categories.isEmpty) return const SizedBox.shrink();
      final double cardRadius = isIOSSheet ? 14.0 : 18.0;
      return Container(
        decoration: BoxDecoration(
          color: isIOSSheet
              ? iosCardBackground
              : isGlass
              ? (isDarkMode
                    ? Colors.white.withValues(alpha: 0.07)
                    : Colors.white.withValues(alpha: 0.55))
              : (isDarkMode ? const Color(0xFF141418) : Colors.white),
          borderRadius: BorderRadius.circular(cardRadius),
          border: isIOSSheet ? null : Border.all(
            color: isGlass
                ? (isDarkMode
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.white.withValues(alpha: 0.85))
                : (isDarkMode
                      ? const Color(0xFF27272A)
                      : const Color(0xFFE4E4E7)),
            width: isGlass ? 0.8 : 1,
          ),
          boxShadow: isIOSSheet ? null : isDarkMode
              ? (isGlass
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null)
              : [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isGlass ? 0.03 : 0.02,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(cardRadius - 0.5),
          child: Column(
            children: List.generate(categories.length, (index) {
              final cat = categories[index];
              final isLast = index == categories.length - 1;
              final catName = isAr ? cat.nameAr : cat.nameEn;
              final meta = CategoryIconHelper.getMeta(cat.id, catName);
              final isSelected = cat.id == selectedCategoryId;

              final BorderRadius itemRadius;
              if (categories.length == 1) {
                itemRadius = BorderRadius.circular(cardRadius - 0.5);
              } else if (index == 0) {
                itemRadius = BorderRadius.vertical(
                  top: Radius.circular(cardRadius - 0.5),
                );
              } else if (isLast) {
                itemRadius = BorderRadius.vertical(
                  bottom: Radius.circular(cardRadius - 0.5),
                );
              } else {
                itemRadius = BorderRadius.zero;
              }

              return Column(
                children: [
                  Material(
                    color: isIOSSheet
                        ? iosCardBackground
                        : isGlass
                        ? Colors.transparent
                        : (isDarkMode ? const Color(0xFF141418) : Colors.white),
                    borderRadius: itemRadius,
                    child: InkWell(
                      borderRadius: itemRadius,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          selectedCategoryId = cat.id;
                          categorySearchQuery = '';
                          categorySearchController.clear();
                        });
                        returnToPage0();
                      },
                      splashColor: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: 0.04),
                      highlightColor: (isDarkMode ? Colors.white : Colors.black)
                          .withValues(alpha: 0.02),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: isIOSSheet ? 10 : 12,
                        ),
                        child: Row(
                          children: [
                            // Keep category glyphs monochrome on iOS.
                            Container(
                              width: isIOSSheet ? 38 : 40,
                              height: isIOSSheet ? 38 : 40,
                              decoration: BoxDecoration(
                                color: isIOSSheet
                                    ? iosInsetBackground
                                    : isDarkMode
                                    ? const Color(0xFF27272A)
                                    : const Color(0xFFE4E4E7),
                                borderRadius: BorderRadius.circular(
                                  isIOSSheet ? 19 : 12,
                                ),
                                border: isIOSSheet ? null : Border.all(
                                  color: isDarkMode
                                      ? const Color(0xFF3F3F46)
                                      : const Color(0xFFD4D4D8),
                                  width: 0.8,
                                ),
                              ),
                              child: Icon(
                                meta.icon,
                                size: 20,
                                color: isIOSSheet
                                    ? (isDarkMode
                                        ? const Color(0xFFE4E4E7)
                                        : const Color(0xFF27272A))
                                    : isDarkMode
                                    ? Colors.white
                                    : const Color(0xFF09090B),
                              ),
                            ),
                            const SizedBox(width: 14),

                            // Category Name
                            Expanded(
                              child: Text(
                                catName,
                                style: TextStyle(
                                  color: isDarkMode
                                      ? const Color(0xFFE4E4E7)
                                      : const Color(0xFF09090B),
                                  fontSize: isIOSSheet ? 16 : 15.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : (isIOSSheet
                                          ? FontWeight.w500
                                          : FontWeight.w600),
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),

                            // Selection Checkmark
                            if (isSelected)
                              Icon(
                                Icons.check_rounded,
                                size: 21,
                                color: isDarkMode
                                    ? Colors.white
                                    : const Color(0xFF09090B),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!isLast)
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: isIOSSheet ? 0 : 70,
                        end: isIOSSheet ? 0 : 16,
                      ),
                      child: Divider(
                        height: 1,
                        thickness: isIOSSheet ? 0.5 : 1,
                        color: isIOSSheet
                            ? iosSeparatorColor
                            : isGlass
                            ? (isDarkMode
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.05))
                            : (isDarkMode
                                  ? const Color(0xFF27272A)
                                  : const Color(0xFFF1F1F5)),
                      ),
                    ),
                ],
              );
            }),
          ),
        ),
      );
    }

    return PopScope(
      canPop: currentPage == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (currentPage != 0) {
          returnToPage0();
        }
      },
      child: Directionality(
        textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: isPage
                  ? double.infinity
                  : math.min(screenHeight * 0.93, screenHeight - 28),
              decoration: isIOSSheet
                  ? BoxDecoration(
                      color: iosGroupedBackground,
                    )
                  : (isIOSSheet || isPage)
                  ? const BoxDecoration(color: Colors.transparent)
                  : BoxDecoration(
                      color: isDarkMode
                          ? const Color(0xFF121214)
                          : Colors.white,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(32),
                      ),
                      border: Border.all(
                        color: isDarkMode
                            ? const Color(0xFF27272A)
                            : const Color(0xFFE4E4E7),
                        width: 1,
                      ),
                    ),
              padding: const EdgeInsets.only(
                bottom: 8,
                top: 0,
                left: 16,
                right: 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // GlassModalSheet provides the iOS drag indicator.
                  if (!isIOSSheet && !isPage)
                    Center(
                      child: Container(
                        height: 4,
                        width: 38,
                        margin: const EdgeInsets.only(top: 10, bottom: 8),
                        decoration: BoxDecoration(
                          color: isDarkMode
                              ? Colors.grey[800]
                              : Colors.grey[300],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                  // Horizontal Sliding PageView
                  Expanded(
                    child: PageView(
                      clipBehavior: Clip.none,
                      controller: pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      onPageChanged: (idx) {
                        setState(() => currentPage = idx);
                        if (idx != 0) {}
                      },
                      children: [
                        // ─── PAGE 0: MAIN TRANSACTION FORM ───
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                              // Top Bar (Page 0) - Fixed
                              Padding(
                                padding: EdgeInsets.only(
                                  top: isPage
                                      ? 14.0
                                      : (isIOSSheet ? 12.0 : 8.0),
                                  bottom: 12.0,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    // Close Button (X)
                                    if (isIOSSheet)
                                      GlassButton(
                                        width: 44,
                                        height: 44,
                                        shape: const LiquidOval(),
                                        useOwnLayer: true,
                                        quality: GlassQuality.premium,
                                        settings: isDarkMode
                                            ? LiquidGlassSettings.ios27Dark
                                                  .copyWith(
                                                    glassColor: const Color(
                                                      0x18FFFFFF,
                                                    ),
                                                    frostOpacity: 0.65,
                                                  )
                                            : LiquidGlassSettings.ios27Light
                                                  .copyWith(
                                                    glassColor: const Color(
                                                      0x80F8F8F8,
                                                    ),
                                                    frostOpacity: 0.65,
                                                  ),
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          Navigator.pop(context);
                                        },
                                        icon: Icon(
                                          CupertinoIcons.xmark,
                                          size: 22,
                                          color: isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF18181B),
                                        ),
                                      )
                                    else
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => Navigator.pop(context),
                                          borderRadius: BorderRadius.circular(
                                            21,
                                          ),
                                          child: Container(
                                            height: 42,
                                            width: 42,
                                            decoration: BoxDecoration(
                                              color: isDarkMode
                                                  ? const Color(0xFF18181B)
                                                  : const Color(0xFFF4F4F5),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isDarkMode
                                                    ? const Color(0xFF27272A)
                                                    : const Color(0xFFE4E4E7),
                                              ),
                                            ),
                                            child: Icon(
                                              Icons.close_rounded,
                                              size: 21,
                                              color: isDarkMode
                                                  ? Colors.white70
                                                  : Colors.black87,
                                            ),
                                          ),
                                        ),
                                      ),

                                    // Title: New / Edit Transaction
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Text(
                                          widget.editing != null
                                              ? (context.l10n.editTransaction)
                                              : (context.l10n.newTransaction),
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 17.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.3,
                                            color: isDarkMode
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Confirm Button (✓)
                                    if (isIOSSheet && isDarkMode)
                                      Semantics(
                                        label: context.l10n.save,
                                        button: true,
                                        child: Material(
                                          color: Colors.white,
                                          shape: const CircleBorder(),
                                          elevation: 2,
                                          shadowColor: Colors.black.withValues(alpha: 0.2),
                                          child: InkWell(
                                            customBorder: const CircleBorder(),
                                            onTap: isSubmitting
                                                ? null
                                                : () {
                                                    HapticFeedback.selectionClick();
                                                    submitTransaction();
                                                  },
                                            child: SizedBox(
                                              width: 44,
                                              height: 44,
                                              child: Center(
                                                child: isSubmitting
                                                    ? AppProgressIndicator.small(
                                                        color: const Color(0xFF111111),
                                                      )
                                                    : const Icon(
                                                        CupertinoIcons.check_mark,
                                                        size: 23,
                                                        color: Color(0xFF111111),
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                    else if (isIOSSheet)
                                      GlassButton.custom(
                                        width: 44,
                                        height: 44,
                                        shape: const LiquidOval(),
                                        useOwnLayer: true,
                                        quality: GlassQuality.premium,
                                        settings: LiquidGlassSettings.ios27Light
                                            .copyWith(
                                              glassColor: const Color(0xEB111111),
                                              frostOpacity: 0.90,
                                            ),
                                        onTap: () {
                                          if (isSubmitting) return;
                                          HapticFeedback.selectionClick();
                                          submitTransaction();
                                        },
                                        child: Center(
                                          child: isSubmitting
                                              ? AppProgressIndicator.small(
                                                  color: Colors.white,
                                                )
                                              : Icon(
                                                  CupertinoIcons.check_mark,
                                                  size: 23,
                                                  color: Colors.white,
                                                ),
                                        ),
                                      )
                                    else
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: isSubmitting
                                              ? null
                                              : submitTransaction,
                                          borderRadius: BorderRadius.circular(
                                            21,
                                          ),
                                          child: Container(
                                            height: 42,
                                            width: 42,
                                            decoration: BoxDecoration(
                                              color: isDarkMode
                                                  ? Colors.white
                                                  : Colors.black,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Center(
                                              child: isSubmitting
                                                  ? AppProgressIndicator.small(
                                                      color: isDarkMode
                                                          ? Colors.black
                                                          : Colors.white,
                                                    )
                                                  : Icon(
                                                      Icons.check_rounded,
                                                      size: 22,
                                                      color: isDarkMode
                                                          ? Colors.black
                                                          : Colors.white,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              // Scrollable Form Content
                              Expanded(
                                child: SingleChildScrollView(
                                  physics: const AlwaysScrollableScrollPhysics(
                                    parent: BouncingScrollPhysics(),
                                  ),
                                  padding: const EdgeInsets.only(bottom: 72),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.manual,
                                  child: _KeyboardScrollPadding(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        // 3 Tabs Switcher (Expense, Income, Transfer)
                                        if (isIOSSheet && !isAdjustment)
                                          const SizedBox(height: 12),
                                        if (isIOSSheet && !isAdjustment)
                                          GlassSegmentedControl(
                                            selectedIndex: isExpense
                                                ? 0
                                                : (isIncome ? 1 : 2),
                                            onSegmentSelected: (idx) {
                                              HapticFeedback.selectionClick();
                                              _selectGlassTab(
                                                idx == 0
                                                    ? TransactionType.expense
                                                    : (idx == 1
                                                          ? TransactionType
                                                                .income
                                                          : TransactionType
                                                                .transfer),
                                              );
                                            },
                                            segments: [
                                              GlassSegment(
                                                id: TransactionType.expense,
                                                icon: tabLabel(
                                                  widget.isCapitalMode
                                                      ? (isAr
                                                            ? 'سحب'
                                                            : 'Withdraw')
                                                      : context.l10n.expense4,
                                                  TransactionType.expense,
                                                ),
                                                semanticLabel:
                                                    widget.isCapitalMode
                                                    ? (isAr
                                                          ? 'سحب'
                                                          : 'Withdraw')
                                                    : context.l10n.expense4,
                                              ),
                                              GlassSegment(
                                                id: TransactionType.income,
                                                icon: tabLabel(
                                                  widget.isCapitalMode
                                                      ? (isAr
                                                            ? 'إيداع'
                                                            : 'Top up')
                                                      : context.l10n.income,
                                                  TransactionType.income,
                                                ),
                                                semanticLabel:
                                                    widget.isCapitalMode
                                                    ? (isAr
                                                          ? 'إيداع'
                                                          : 'Top up')
                                                    : context.l10n.income,
                                              ),
                                              if (!widget.hideTransferTab &&
                                                  widget.editing == null)
                                                GlassSegment(
                                                  id: TransactionType.transfer,
                                                  icon: tabLabel(
                                                    context.l10n.transfer,
                                                    TransactionType.transfer,
                                                  ),
                                                  semanticLabel:
                                                      context.l10n.transfer,
                                                ),
                                            ],
                                            height: 42,
                                            quality: GlassQuality.standard,
                                            indicatorExpansion:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                ),
                                            backgroundColor: isDarkMode
                                                ? Colors.white.withValues(
                                                    alpha: 0.08,
                                                  )
                                                : Colors.black.withValues(
                                                    alpha: 0.06,
                                                  ),
                                            indicatorColor: isDarkMode
                                                ? Colors.white
                                                : Colors.black,
                                            selectedTextStyle: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: isDarkMode
                                                  ? Colors.black
                                                  : Colors.white,
                                            ),
                                            unselectedTextStyle: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                              color: isDarkMode
                                                  ? Colors.white.withValues(
                                                      alpha: 0.6,
                                                    )
                                                  : Colors.black.withValues(
                                                      alpha: 0.55,
                                                    ),
                                            ),
                                          )
                                        else if (!isAdjustment)
                                          Container(
                                            height: 48,
                                            padding: const EdgeInsets.all(3.5),
                                            decoration: BoxDecoration(
                                              color: isDarkMode
                                                  ? const Color(0xFF18181B)
                                                  : const Color(0xFFF4F4F5),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: isDarkMode
                                                    ? const Color(0xFF27272A)
                                                    : const Color(0xFFE4E4E7),
                                              ),
                                            ),
                                            child: LayoutBuilder(
                                              builder: (context, constraints) {
                                                final totalWidth =
                                                    constraints.maxWidth;
                                                final showTransferTab =
                                                    !widget.hideTransferTab &&
                                                    widget.editing == null;
                                                final tabWidth =
                                                    totalWidth /
                                                    (showTransferTab ? 3 : 2);
                                                final selectedIndex = isExpense
                                                    ? 0
                                                    : (isIncome ? 1 : 2);
                                                return Stack(
                                                  children: [
                                                    AnimatedPositionedDirectional(
                                                      duration: const Duration(
                                                        milliseconds: 250,
                                                      ),
                                                      curve:
                                                          Curves.fastOutSlowIn,
                                                      start:
                                                          selectedIndex *
                                                          tabWidth,
                                                      top: 0,
                                                      bottom: 0,
                                                      width: tabWidth,
                                                      child: Container(
                                                        decoration: BoxDecoration(
                                                          color: isDarkMode
                                                              ? const Color(
                                                                  0xFF27272A,
                                                                )
                                                              : Colors.white,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                11,
                                                              ),
                                                          border: Border.all(
                                                            color: isDarkMode
                                                                ? Colors.white
                                                                      .withValues(
                                                                        alpha:
                                                                            0.08,
                                                                      )
                                                                : Colors.black
                                                                      .withValues(
                                                                        alpha:
                                                                            0.06,
                                                                      ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    Row(
                                                      children: [
                                                        _buildSegmentTab(
                                                          label:
                                                              widget
                                                                  .isCapitalMode
                                                              ? (isAr
                                                                    ? 'سحب'
                                                                    : 'Withdraw')
                                                              : context
                                                                    .l10n
                                                                    .expense4,
                                                          isSelected: isExpense,
                                                          activeColor:
                                                              const Color(
                                                                0xFFF43F5E,
                                                              ),
                                                          isDarkMode:
                                                              isDarkMode,
                                                          onTap: () {
                                                            HapticFeedback.selectionClick();
                                                            setState(() {
                                                              activeType =
                                                                  TransactionType
                                                                      .expense;
                                                              _syncAssetTitleForType(
                                                                TransactionType
                                                                    .expense,
                                                              );
                                                            });
                                                          },
                                                        ),
                                                        _buildSegmentTab(
                                                          label:
                                                              widget
                                                                  .isCapitalMode
                                                              ? (isAr
                                                                    ? 'إيداع'
                                                                    : 'Top up')
                                                              : context
                                                                    .l10n
                                                                    .income,
                                                          isSelected: isIncome,
                                                          activeColor:
                                                              const Color(
                                                                0xFF10B981,
                                                              ),
                                                          isDarkMode:
                                                              isDarkMode,
                                                          onTap: () {
                                                            HapticFeedback.selectionClick();
                                                            setState(() {
                                                              activeType =
                                                                  TransactionType
                                                                      .income;
                                                              _syncAssetTitleForType(
                                                                TransactionType
                                                                    .income,
                                                              );
                                                            });
                                                          },
                                                        ),
                                                        if (!widget
                                                                .hideTransferTab &&
                                                            widget.editing ==
                                                                null)
                                                          _buildSegmentTab(
                                                            label: context
                                                                .l10n
                                                                .transfer,
                                                            isSelected:
                                                                isTransfer,
                                                            activeColor:
                                                                const Color(
                                                                  0xFF3B82F6,
                                                                ),
                                                            isDarkMode:
                                                                isDarkMode,
                                                            onTap: () {
                                                              HapticFeedback.selectionClick();
                                                              setState(() {
                                                                activeType =
                                                                    TransactionType
                                                                        .transfer;
                                                              });
                                                            },
                                                          ),
                                                      ],
                                                    ),
                                                  ],
                                                );
                                              },
                                            ),
                                          ),

                                        SizedBox(height: isAdjustment ? 6 : 18),

                                        if (isAdjustment) ...[
                                          Container(
                                            key: const ValueKey(
                                              'adjustment_fixed_notice',
                                            ),
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: isDarkMode
                                                  ? const Color(0xFF153746)
                                                  : const Color(0xFFE5F3F8),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: Text(
                                              isAr
                                                  ? 'قيمة التسوية ثابتة. لتغيير المبلغ احذف العملية واعمل تسوية جديدة.'
                                                  : 'Adjustment amounts are fixed. Delete and readjust to change the amount.',
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                        ],

                                        // Amount Display Area (Dynamic auto-scaling, max 12 digits)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          child: Column(
                                            children: [
                                              ValueListenableBuilder<
                                                TextEditingValue
                                              >(
                                                valueListenable:
                                                    amountController,
                                                builder: (context, value, _) {
                                                  final rawDigits = value.text
                                                      .replaceAll(
                                                        RegExp(r'[^0-9\.]'),
                                                        '',
                                                      );
                                                  final length =
                                                      rawDigits.length;
                                                  final double amountFontSize;
                                                  final double symbolFontSize;
                                                  final double letterSpacing;

                                                  if (length <= 6) {
                                                    amountFontSize = 48;
                                                    symbolFontSize = 26;
                                                    letterSpacing = -0.5;
                                                  } else if (length <= 9) {
                                                    amountFontSize = 42;
                                                    symbolFontSize = 23;
                                                    letterSpacing = -0.4;
                                                  } else if (length <= 12) {
                                                    amountFontSize = 35;
                                                    symbolFontSize = 20;
                                                    letterSpacing = -0.3;
                                                  } else {
                                                    amountFontSize = 30;
                                                    symbolFontSize = 17;
                                                    letterSpacing = -0.2;
                                                  }

                                                  return Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .baseline,
                                                    textBaseline:
                                                        TextBaseline.alphabetic,
                                                    children: [
                                                      AnimatedDefaultTextStyle(
                                                        duration:
                                                            const Duration(
                                                              milliseconds: 150,
                                                            ),
                                                        curve: Curves
                                                            .fastOutSlowIn,
                                                        style: TextStyle(
                                                          fontSize:
                                                              symbolFontSize,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: amountAccent,
                                                        ),
                                                        child: Text(
                                                          sourceCurrencySymbol,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Flexible(
                                                        fit: FlexFit.loose,
                                                        child: IntrinsicWidth(
                                                          child: IgnorePointer(
                                                            ignoring:
                                                                isAdjustment,
                                                            child: TextField(
                                                              controller:
                                                                  amountController,
                                                              readOnly:
                                                                  isAdjustment,
                                                              enableInteractiveSelection:
                                                                  !isAdjustment,
                                                              showCursor:
                                                                  !isAdjustment,
                                                              focusNode:
                                                                  amountFocusNode,
                                                            keyboardType:
                                                                const TextInputType.numberWithOptions(
                                                                  decimal: true,
                                                                ),
                                                            keyboardAppearance:
                                                                isDarkMode
                                                                ? Brightness
                                                                      .dark
                                                                : Brightness
                                                                      .light,
                                                            autofocus: false,
                                                            textAlign: TextAlign
                                                                .center,
                                                            cursorColor:
                                                                amountAccent,
                                                            cursorWidth: 2.2,
                                                            cursorRadius:
                                                                const Radius.circular(
                                                                  2,
                                                                ),
                                                            inputFormatters: [
                                                              _ThousandsSeparatorInputFormatter(
                                                                maxDigits: 12,
                                                              ),
                                                            ],
                                                            style: TextStyle(
                                                              fontFamily: inputFontFamily,
                                                              fontSize:
                                                                  amountFontSize,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: isDarkMode
                                                                  ? Colors.white
                                                                  : const Color(
                                                                      0xFF09090B,
                                                                    ),
                                                              letterSpacing:
                                                                  letterSpacing,
                                                            ),
                                                            decoration: InputDecoration(
                                                              filled: false,
                                                              fillColor: Colors
                                                                  .transparent,
                                                              hintText: '0',
                                                              hintStyle: TextStyle(
                                                                fontFamily: inputFontFamily,
                                                                fontSize:
                                                                    amountFontSize,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color:
                                                                    isDarkMode
                                                                    ? const Color(
                                                                        0xFF3F3F46,
                                                                      )
                                                                    : const Color(
                                                                        0xFFD4D4D8,
                                                                      ),
                                                                letterSpacing:
                                                                    letterSpacing,
                                                              ),
                                                              border:
                                                                  InputBorder
                                                                      .none,
                                                              focusedBorder:
                                                                  InputBorder
                                                                      .none,
                                                              enabledBorder:
                                                                  InputBorder
                                                                      .none,
                                                              errorBorder:
                                                                  InputBorder
                                                                      .none,
                                                              disabledBorder:
                                                                  InputBorder
                                                                      .none,
                                                              isDense: true,
                                                              contentPadding:
                                                                  EdgeInsets
                                                                      .zero,
                                                            ),
                                                          ),
                                                        ),
                                                        ),
                                                      ),
                                                    ],
                                                  );
                                                },
                                              ),
                                              if (!isAdjustment) Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 14,
                                                ),
                                                child: SingleChildScrollView(
                                                  scrollDirection:
                                                      Axis.horizontal,
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [50, 100, 200, 500, 1000].map((
                                                      val,
                                                    ) {
                                                      return Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 4,
                                                            ),
                                                        child: AnimatedScale(
                                                          scale: _pressedQuickAmount == val ? 0.92 : 1,
                                                          duration: const Duration(milliseconds: 110),
                                                          curve: Curves.easeOutCubic,
                                                          child: InkWell(
                                                          onTapDown: (_) => setState(() => _pressedQuickAmount = val),
                                                          onTapUp: (_) => setState(() => _pressedQuickAmount = null),
                                                          onTapCancel: () => setState(() => _pressedQuickAmount = null),
                                                          splashColor: amountAccent.withValues(alpha: 0.12),
                                                          highlightColor: amountAccent.withValues(alpha: 0.08),
                                                          onTap: () {
                                                            HapticFeedback.selectionClick();
                                                            setState(() {
                                                              final normalized =
                                                                  _cleanNumberString(
                                                                    amountController
                                                                        .text,
                                                                  );
                                                              final cur =
                                                                  double.tryParse(
                                                                    normalized,
                                                                  ) ??
                                                                  0.0;
                                                              final nextVal =
                                                                  (cur + val)
                                                                      .toStringAsFixed(
                                                                        0,
                                                                      );
                                                              if (nextVal
                                                                      .length <=
                                                                  12) {
                                                                final formatted =
                                                                    _formatThousands(
                                                                      nextVal,
                                                                    );
                                                                amountController
                                                                    .value = TextEditingValue(
                                                                  text:
                                                                      formatted,
                                                                  selection: TextSelection.collapsed(
                                                                    offset: formatted
                                                                        .length,
                                                                  ),
                                                                );
                                                              }
                                                            });
                                                          },
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          child: Container(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      14,
                                                                  vertical: 7,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: isGlass
                                                                  ? (isDarkMode
                                                                        ? Colors.white.withValues(
                                                                            alpha:
                                                                                0.08,
                                                                          )
                                                                        : Colors.white.withValues(
                                                                            alpha:
                                                                                0.55,
                                                                          ))
                                                                  : (isDarkMode
                                                                        ? const Color(
                                                                            0xFF18181B,
                                                                          )
                                                                        : const Color(
                                                                            0xFFF4F4F5,
                                                                          )),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    20,
                                                                  ),
                                                              border: Border.all(
                                                                color: isGlass
                                                                    ? (isDarkMode
                                                                          ? Colors.white.withValues(
                                                                              alpha: 0.14,
                                                                            )
                                                                          : Colors.white.withValues(
                                                                              alpha: 0.85,
                                                                            ))
                                                                    : (isDarkMode
                                                                          ? const Color(
                                                                              0xFF27272A,
                                                                            )
                                                                          : const Color(
                                                                              0xFFE4E4E7,
                                                                            )),
                                                                width: isGlass
                                                                    ? 0.8
                                                                    : 1.0,
                                                              ),
                                                              boxShadow: isGlass
                                                                  ? [
                                                                      BoxShadow(
                                                                        color: Colors.black.withValues(
                                                                          alpha:
                                                                              isDarkMode
                                                                              ? 0.12
                                                                              : 0.03,
                                                                        ),
                                                                        blurRadius:
                                                                            6,
                                                                        offset:
                                                                            const Offset(
                                                                              0,
                                                                              2,
                                                                            ),
                                                                      ),
                                                                    ]
                                                                  : null,
                                                            ),
                                                            child: Text(
                                                              '+$val',
                                                              style: TextStyle(
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: isGlass
                                                                    ? (isDarkMode
                                                                          ? Colors.white.withValues(
                                                                              alpha: 0.90,
                                                                            )
                                                                          : const Color(
                                                                              0xFF18181B,
                                                                            ))
                                                                    : (isDarkMode
                                                                          ? Colors.grey[300]
                                                                          : Colors.grey[700]),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        ),
                                                      );
                                                    }).toList(),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        const SizedBox(height: 14),

                                        if (widget.editing != null &&
                                            widget
                                                .editing!
                                                .isCreditCardRepayment)
                                          _buildCreditCardRepaymentEditSummary(
                                            widget.editing!,
                                            isDarkMode: isDarkMode,
                                            isAr: isAr,
                                          ),

                                        if (isAssetOperatingMode &&
                                            hasValidSelectedWallet &&
                                            assetAcc.currency
                                                    .trim()
                                                    .toUpperCase() !=
                                                selectedAccount.currency
                                                    .trim()
                                                    .toUpperCase())
                                          _buildAssetCurrencyConversionCard(
                                            assetCurrency: assetAcc.currency
                                                .trim()
                                                .toUpperCase(),
                                            walletCurrency: selectedAccount
                                                .currency
                                                .trim()
                                                .toUpperCase(),
                                            isIncome: isIncome,
                                            isDarkMode: isDarkMode,
                                            isGlass: isGlass,
                                            isAr: isAr,
                                            themeColor: themeColor,
                                          ),

                                        // Account & Category Selectors (or Transfer Row) with smooth fluid transition
                                        AnimatedSize(
                                          duration: const Duration(
                                            milliseconds: 260,
                                          ),
                                          curve: Curves.fastOutSlowIn,
                                          alignment: Alignment.topCenter,
                                          child: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 200,
                                            ),
                                            switchInCurve: Curves.easeOut,
                                            switchOutCurve: Curves.easeIn,
                                            transitionBuilder:
                                                (child, animation) {
                                                  return FadeTransition(
                                                    opacity: animation,
                                                    child: child,
                                                  );
                                                },
                                            child: isAdjustment
                                                ? Builder(
                                                    builder: (context) {
                                                      final editingTx =
                                                          widget.editing!;
                                                      final hasSourceAccount =
                                                          editingTx.toAccountId !=
                                                              null &&
                                                          editingTx.accountId !=
                                                              null &&
                                                          editingTx.toAccountId !=
                                                              editingTx
                                                                  .accountId;
                                                      final sourceAccountName =
                                                          hasSourceAccount
                                                          ? availableAccounts
                                                                .where(
                                                                  (a) =>
                                                                      a.id ==
                                                                      editingTx
                                                                          .accountId
                                                                          .toString(),
                                                                )
                                                                .map((a) => a.name)
                                                                .firstOrNull
                                                          : null;
                                                      final lockedCardDecoration = BoxDecoration(
                                                        color: isGlass
                                                            ? (isDarkMode
                                                                  ? Colors.white
                                                                        .withValues(
                                                                          alpha:
                                                                              0.07,
                                                                        )
                                                                  : Colors.white
                                                                        .withValues(
                                                                          alpha:
                                                                              0.52,
                                                                        ))
                                                            : (isDarkMode
                                                                  ? const Color(
                                                                      0xFF18181B,
                                                                    )
                                                                  : const Color(
                                                                      0xFFF4F4F5,
                                                                    )),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              18,
                                                            ),
                                                        border: Border.all(
                                                          color: isGlass
                                                              ? (isDarkMode
                                                                    ? Colors.white.withValues(
                                                                        alpha:
                                                                            0.12,
                                                                      )
                                                                    : Colors.white.withValues(
                                                                        alpha:
                                                                            0.85,
                                                                      ))
                                                              : (isDarkMode
                                                                    ? const Color(
                                                                        0xFF27272A,
                                                                      )
                                                                    : const Color(
                                                                        0xFFE4E4E7,
                                                                      )),
                                                          width: isGlass
                                                              ? 0.8
                                                              : 1.0,
                                                        ),
                                                        boxShadow: isGlass
                                                            ? [
                                                                BoxShadow(
                                                                  color: Colors.black.withValues(
                                                                    alpha: isDarkMode
                                                                        ? 0.12
                                                                        : 0.03,
                                                                  ),
                                                                  blurRadius: 8,
                                                                  offset:
                                                                      const Offset(
                                                                        0,
                                                                        2,
                                                                      ),
                                                                ),
                                                              ]
                                                            : null,
                                                      );
                                                      final badgeBg = isGlass
                                                          ? (isDarkMode
                                                                ? Colors.white
                                                                      .withValues(
                                                                        alpha:
                                                                            0.10,
                                                                      )
                                                                : Colors.black
                                                                      .withValues(
                                                                        alpha:
                                                                            0.05,
                                                                      ))
                                                          : (isDarkMode
                                                                ? const Color(
                                                                    0xFF27272A,
                                                                  )
                                                                : const Color(
                                                                    0xFFE4E4E7,
                                                                  ));
                                                      final lockColor = isGlass
                                                          ? (isDarkMode
                                                                ? Colors.white
                                                                      .withValues(
                                                                        alpha:
                                                                            0.45,
                                                                      )
                                                                : Colors.black
                                                                      .withValues(
                                                                        alpha:
                                                                            0.35,
                                                                      ))
                                                          : (isDarkMode
                                                                ? Colors.grey[400]
                                                                : Colors.grey[500]);
                                                      return Column(
                                                        key: const ValueKey(
                                                          'fixed_adjustment_fields',
                                                        ),
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  left: 4,
                                                                  right: 4,
                                                                  bottom: 7,
                                                                ),
                                                            child: Text(
                                                              context
                                                                  .l10n
                                                                  .category2,
                                                              style: TextStyle(
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color: isDarkMode
                                                                    ? Colors
                                                                          .grey[400]
                                                                    : Colors
                                                                          .grey[600],
                                                              ),
                                                            ),
                                                          ),
                                                          Container(
                                                            key: const ValueKey(
                                                              'adjustment_locked_category',
                                                            ),
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      16,
                                                                  vertical: 14,
                                                                ),
                                                            decoration:
                                                                lockedCardDecoration,
                                                            child: Row(
                                                              children: [
                                                                Container(
                                                                  width: 40,
                                                                  height: 40,
                                                                  decoration: BoxDecoration(
                                                                    color:
                                                                        badgeBg,
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          12,
                                                                        ),
                                                                  ),
                                                                  child: Icon(
                                                                    isIOSSheet
                                                                        ? CupertinoIcons
                                                                              .ellipsis
                                                                        : Icons
                                                                              .more_horiz_rounded,
                                                                    size: 20,
                                                                    color: isDarkMode
                                                                        ? const Color(
                                                                            0xFFB794F6,
                                                                          )
                                                                        : const Color(
                                                                            0xFF7C3AED,
                                                                          ),
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  width: 12,
                                                                ),
                                                                Expanded(
                                                                  child: Text(
                                                                    isAr
                                                                        ? 'تعديل الرصيد'
                                                                        : 'Balance Adjustment',
                                                                    style: TextStyle(
                                                                      fontSize:
                                                                          15.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      color: isDarkMode
                                                                          ? Colors
                                                                                .white
                                                                          : Colors
                                                                                .black,
                                                                    ),
                                                                  ),
                                                                ),
                                                                Icon(
                                                                  Icons
                                                                      .lock_outline_rounded,
                                                                  size: 18,
                                                                  color:
                                                                      lockColor,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 14,
                                                          ),
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  left: 4,
                                                                  right: 4,
                                                                  bottom: 7,
                                                                ),
                                                            child: Text(
                                                              context
                                                                  .l10n
                                                                  .account,
                                                              style: TextStyle(
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color: isDarkMode
                                                                    ? Colors
                                                                          .grey[400]
                                                                    : Colors
                                                                          .grey[600],
                                                              ),
                                                            ),
                                                          ),
                                                          Container(
                                                            key: const ValueKey(
                                                              'adjustment_locked_account',
                                                            ),
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      16,
                                                                  vertical: 14,
                                                                ),
                                                            decoration:
                                                                lockedCardDecoration,
                                                            child: Row(
                                                              children: [
                                                                Container(
                                                                  width: 40,
                                                                  height: 40,
                                                                  decoration: BoxDecoration(
                                                                    color:
                                                                        badgeBg,
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          12,
                                                                        ),
                                                                  ),
                                                                  child: Icon(
                                                                    selectedAccount
                                                                        .icon,
                                                                    size: 21,
                                                                    color: isDarkMode
                                                                        ? Colors
                                                                              .white
                                                                        : Colors
                                                                              .black,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  width: 12,
                                                                ),
                                                                Expanded(
                                                                  child: Column(
                                                                    crossAxisAlignment:
                                                                        CrossAxisAlignment
                                                                            .start,
                                                                    children: [
                                                                      Text(
                                                                        selectedAccount
                                                                            .name,
                                                                        style: TextStyle(
                                                                          fontSize:
                                                                              15.5,
                                                                          fontWeight:
                                                                              FontWeight.w700,
                                                                          color: isDarkMode
                                                                              ? Colors.white
                                                                              : Colors.black,
                                                                        ),
                                                                      ),
                                                                      if (sourceAccountName !=
                                                                          null)
                                                                        Text(
                                                                          isAr
                                                                              ? 'المصدر: $sourceAccountName'
                                                                              : 'Source: $sourceAccountName',
                                                                          style: TextStyle(
                                                                            fontSize:
                                                                                12.5,
                                                                            fontWeight:
                                                                                FontWeight.w500,
                                                                            color: isDarkMode
                                                                                ? Colors.grey[400]
                                                                                : Colors.grey[600],
                                                                          ),
                                                                        ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                Icon(
                                                                  Icons
                                                                      .lock_outline_rounded,
                                                                  size: 18,
                                                                  color:
                                                                      lockColor,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ],
                                                      );
                                                    },
                                                  )
                                                : isAssetOperatingMode
                                                ? _buildAssetOperatingDirectionSection(
                                                    asset: assetAcc,
                                                    wallet: selectedAccount,
                                                    hasWallet:
                                                        hasValidSelectedWallet,
                                                    isIncome: isIncome,
                                                    isDarkMode: isDarkMode,
                                                    isGlass: isGlass,
                                                    isAr: isAr,
                                                    themeColor: themeColor,
                                                    onPickWallet: () =>
                                                        openWalletPicker(
                                                          'single',
                                                        ),
                                                    onToggleDirection: () {
                                                      final next = isIncome
                                                          ? TransactionType
                                                                .expense
                                                          : TransactionType
                                                                .income;
                                                      if (isGlass) {
                                                        _selectGlassTab(next);
                                                      } else {
                                                        HapticFeedback.selectionClick();
                                                        setState(() {
                                                          activeType = next;
                                                          _syncAssetTitleForType(
                                                            next,
                                                          );
                                                        });
                                                      }
                                                    },
                                                  )
                                                : isTransfer
                                                ? Column(
                                                    key: const ValueKey(
                                                      'transfer_mode_content',
                                                    ),
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      // Label: From Account
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 4,
                                                              right: 4,
                                                              bottom: 7,
                                                            ),
                                                        child: Text(
                                                          context
                                                              .l10n
                                                              .fromAccount,
                                                          style: TextStyle(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isDarkMode
                                                                ? Colors
                                                                      .grey[400]
                                                                : Colors
                                                                      .grey[600],
                                                          ),
                                                        ),
                                                      ),
                                                      // Top Button: From Account
                                                      InkWell(
                                                        onTap: () =>
                                                            openWalletPicker(
                                                              'from',
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              18,
                                                            ),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 16,
                                                                vertical: 14,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: isIOSSheet ? iosCardBackground : isGlass
                                                                ? (isDarkMode
                                                                      ? Colors.white.withValues(
                                                                          alpha:
                                                                              0.07,
                                                                        )
                                                                      : Colors.white.withValues(
                                                                          alpha:
                                                                              0.52,
                                                                        ))
                                                                : (isDarkMode
                                                                      ? const Color(
                                                                          0xFF18181B,
                                                                        )
                                                                      : const Color(
                                                                          0xFFF4F4F5,
                                                                        )),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  18,
                                                                ),
                                                            border: Border.all(
                                                              color: isGlass
                                                                  ? (isDarkMode
                                                                        ? Colors.white.withValues(
                                                                            alpha:
                                                                                0.12,
                                                                          )
                                                                        : Colors.white.withValues(
                                                                            alpha:
                                                                                0.85,
                                                                          ))
                                                                  : (isDarkMode
                                                                        ? const Color(
                                                                            0xFF27272A,
                                                                          )
                                                                        : const Color(
                                                                            0xFFE4E4E7,
                                                                          )),
                                                              width: isGlass
                                                                  ? 0.8
                                                                  : 1.0,
                                                            ),
                                                            boxShadow: isGlass
                                                                ? [
                                                                    BoxShadow(
                                                                      color: Colors.black.withValues(
                                                                        alpha:
                                                                            isDarkMode
                                                                            ? 0.12
                                                                            : 0.03,
                                                                      ),
                                                                      blurRadius:
                                                                          8,
                                                                      offset:
                                                                          const Offset(
                                                                            0,
                                                                            2,
                                                                          ),
                                                                    ),
                                                                  ]
                                                                : null,
                                                          ),
                                                          child: Row(
                                                            children: [
                                                              Container(
                                                                width: 40,
                                                                height: 40,
                                                                decoration: BoxDecoration(
                                                                  color: isIOSSheet ? iosInsetBackground : const Color(0xFFF43F5E).withValues(alpha: 0.12),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        12,
                                                                      ),
                                                                ),
                                                                child: Icon(
                                                                  fromAccount
                                                                      .icon,
                                                                  size: 20,
                                                                  color: isIOSSheet ? (isDarkMode ? Colors.white70 : const Color(0xFF27272A)) : const Color(0xFFF43F5E),
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                width: 12,
                                                              ),
                                                              Expanded(
                                                                child: Text(
                                                                  fromAccount
                                                                      .name,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        15.5,
                                                                    fontWeight: isIOSSheet ? FontWeight.w500 : FontWeight.w700,
                                                                    color:
                                                                        isDarkMode
                                                                        ? Colors
                                                                              .white
                                                                        : Colors
                                                                              .black,
                                                                  ),
                                                                ),
                                                              ),
                                                              Icon(
                                                                appForwardIconOf(
                                                                  context,
                                                                ),
                                                                size: 22,
                                                                color:
                                                                    isDarkMode
                                                                    ? Colors
                                                                          .grey[400]
                                                                    : Colors
                                                                          .grey[500],
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),

                                                      // Middle: Down Arrow / Swap Button
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              vertical: 6,
                                                            ),
                                                        child: Center(
                                                          child: Material(
                                                            color: Colors
                                                                .transparent,
                                                            child: InkWell(
                                                              onTap: () {
                                                                HapticFeedback.selectionClick();
                                                                setState(() {
                                                                  final temp =
                                                                      fromAccountId;
                                                                  fromAccountId =
                                                                      toAccountId;
                                                                  toAccountId =
                                                                      temp;
                                                                });
                                                              },
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    20,
                                                                  ),
                                                              child: Container(
                                                                width: 40,
                                                                height: 40,
                                                                decoration: BoxDecoration(
                                                                  color: isGlass
                                                                      ? (isDarkMode
                                                                            ? Colors.white.withValues(
                                                                                alpha: 0.08,
                                                                              )
                                                                            : Colors.white.withValues(
                                                                                alpha: 0.60,
                                                                              ))
                                                                      : (isDarkMode
                                                                            ? const Color(
                                                                                0xFF18181B,
                                                                              )
                                                                            : const Color(
                                                                                0xFFF4F4F5,
                                                                              )),
                                                                  shape: BoxShape
                                                                      .circle,
                                                                  border: Border.all(
                                                                    color:
                                                                        isGlass
                                                                        ? (isDarkMode
                                                                              ? Colors.white.withValues(
                                                                                  alpha: 0.15,
                                                                                )
                                                                              : Colors.white.withValues(
                                                                                  alpha: 0.85,
                                                                                ))
                                                                        : (isDarkMode
                                                                              ? const Color(
                                                                                  0xFF27272A,
                                                                                )
                                                                              : const Color(0xFFE4E4E7)),
                                                                    width:
                                                                        isGlass
                                                                        ? 0.8
                                                                        : 1.5,
                                                                  ),
                                                                  boxShadow:
                                                                      isGlass
                                                                      ? [
                                                                          BoxShadow(
                                                                            color: Colors.black.withValues(
                                                                              alpha: isDarkMode
                                                                                  ? 0.12
                                                                                  : 0.03,
                                                                            ),
                                                                            blurRadius:
                                                                                6,
                                                                            offset: const Offset(
                                                                              0,
                                                                              2,
                                                                            ),
                                                                          ),
                                                                        ]
                                                                      : null,
                                                                ),
                                                                child: Icon(
                                                                  Icons
                                                                      .arrow_downward_rounded,
                                                                  size: 20,
                                                                  color:
                                                                      themeColor,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),

                                                      // Label: To Account
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 4,
                                                              right: 4,
                                                              bottom: 7,
                                                            ),
                                                        child: Text(
                                                          context
                                                              .l10n
                                                              .toAccount,
                                                          style: TextStyle(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isDarkMode
                                                                ? Colors
                                                                      .grey[400]
                                                                : Colors
                                                                      .grey[600],
                                                          ),
                                                        ),
                                                      ),
                                                      // Bottom Button: To Account
                                                      InkWell(
                                                        onTap: () =>
                                                            openWalletPicker(
                                                              'to',
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              18,
                                                            ),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 16,
                                                                vertical: 14,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: isIOSSheet ? iosCardBackground : isGlass
                                                                ? (isDarkMode
                                                                      ? Colors.white.withValues(
                                                                          alpha:
                                                                              0.07,
                                                                        )
                                                                      : Colors.white.withValues(
                                                                          alpha:
                                                                              0.52,
                                                                        ))
                                                                : (isDarkMode
                                                                      ? const Color(
                                                                          0xFF18181B,
                                                                        )
                                                                      : const Color(
                                                                          0xFFF4F4F5,
                                                                        )),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  18,
                                                                ),
                                                            border: Border.all(
                                                              color: isGlass
                                                                  ? (isDarkMode
                                                                        ? Colors.white.withValues(
                                                                            alpha:
                                                                                0.12,
                                                                          )
                                                                        : Colors.white.withValues(
                                                                            alpha:
                                                                                0.85,
                                                                          ))
                                                                  : (isDarkMode
                                                                        ? const Color(
                                                                            0xFF27272A,
                                                                          )
                                                                        : const Color(
                                                                            0xFFE4E4E7,
                                                                          )),
                                                              width: isGlass
                                                                  ? 0.8
                                                                  : 1.0,
                                                            ),
                                                            boxShadow: isGlass
                                                                ? [
                                                                    BoxShadow(
                                                                      color: Colors.black.withValues(
                                                                        alpha:
                                                                            isDarkMode
                                                                            ? 0.12
                                                                            : 0.03,
                                                                      ),
                                                                      blurRadius:
                                                                          8,
                                                                      offset:
                                                                          const Offset(
                                                                            0,
                                                                            2,
                                                                          ),
                                                                    ),
                                                                  ]
                                                                : null,
                                                          ),
                                                          child: Row(
                                                            children: [
                                                              Container(
                                                                width: 40,
                                                                height: 40,
                                                                decoration: BoxDecoration(
                                                                  color: isIOSSheet ? iosInsetBackground : const Color(0xFF10B981).withValues(alpha: 0.12),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        12,
                                                                      ),
                                                                ),
                                                                child: Icon(
                                                                  toAccount
                                                                      .icon,
                                                                  size: 20,
                                                                  color: isIOSSheet ? (isDarkMode ? Colors.white70 : const Color(0xFF27272A)) : const Color(0xFF10B981),
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                width: 12,
                                                              ),
                                                              Expanded(
                                                                child: Text(
                                                                  toAccount
                                                                      .name,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        15.5,
                                                                    fontWeight: isIOSSheet ? FontWeight.w500 : FontWeight.w700,
                                                                    color:
                                                                        isDarkMode
                                                                        ? Colors
                                                                              .white
                                                                        : Colors
                                                                              .black,
                                                                  ),
                                                                ),
                                                              ),
                                                              Icon(
                                                                appForwardIconOf(
                                                                  context,
                                                                ),
                                                                size: 22,
                                                                color:
                                                                    isDarkMode
                                                                    ? Colors
                                                                          .grey[400]
                                                                    : Colors
                                                                          .grey[500],
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  )
                                                : Column(
                                                    key: const ValueKey(
                                                      'expense_income_content',
                                                    ),
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      // Category Selector Card (Tap opens in-sheet category tab)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 4,
                                                              right: 4,
                                                              bottom: 7,
                                                            ),
                                                        child: Text(
                                                          context
                                                              .l10n
                                                              .category2,
                                                          style: TextStyle(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isDarkMode
                                                                ? Colors
                                                                      .grey[400]
                                                                : Colors
                                                                      .grey[600],
                                                          ),
                                                        ),
                                                      ),
                                                      InkWell(
                                                        onTap: () {
                                                          _allowInitialAmountAutoFocus = false;
                                                          amountFocusNode.unfocus();
                                                          titleFocusNode.unfocus();
                                                          descriptionFocusNode.unfocus();
                                                          convertedAmountFocusNode.unfocus();
                                                          FocusScope.of(context).unfocus();
                                                          FocusManager.instance.primaryFocus?.unfocus();
                                                          HapticFeedback.selectionClick();
                                                          setState(
                                                            () =>
                                                                secondaryPageType =
                                                                    'category',
                                                          );
                                                          pageController.animateToPage(
                                                            1,
                                                            duration:
                                                                const Duration(
                                                                  milliseconds:
                                                                      320,
                                                                ),
                                                            curve: Curves
                                                                .easeInOutCubic,
                                                          );
                                                        },
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              isIOSSheet ? 16 : 18,
                                                            ),
                                                        child: Container(
                                                          padding:
                                                              EdgeInsets.symmetric(
                                                                horizontal: 16,
                                                                vertical: isIOSSheet ? 11 : 14,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: isIOSSheet
                                                                ? iosCardBackground
                                                                : isGlass
                                                                ? (isDarkMode
                                                                      ? Colors.white.withValues(
                                                                          alpha:
                                                                              0.07,
                                                                        )
                                                                      : Colors.white.withValues(
                                                                          alpha:
                                                                              0.52,
                                                                        ))
                                                                : (isDarkMode
                                                                      ? const Color(
                                                                          0xFF18181B,
                                                                        )
                                                                      : const Color(
                                                                          0xFFF4F4F5,
                                                                        )),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  isIOSSheet ? 16 : 18,
                                                                ),
                                                            border: isIOSSheet ? null : Border.all(
                                                              color: isGlass
                                                                  ? (isDarkMode
                                                                        ? Colors.white.withValues(
                                                                            alpha:
                                                                                0.12,
                                                                          )
                                                                        : Colors.white.withValues(
                                                                            alpha:
                                                                                0.85,
                                                                          ))
                                                                  : (isDarkMode
                                                                        ? const Color(
                                                                            0xFF27272A,
                                                                          )
                                                                        : const Color(
                                                                            0xFFE4E4E7,
                                                                          )),
                                                              width: isGlass
                                                                  ? 0.8
                                                                  : 1.0,
                                                            ),
                                                            boxShadow: isGlass
                                                                ? [
                                                                    BoxShadow(
                                                                      color: Colors.black.withValues(
                                                                        alpha:
                                                                            isDarkMode
                                                                            ? 0.12
                                                                            : 0.03,
                                                                      ),
                                                                      blurRadius:
                                                                          8,
                                                                      offset:
                                                                          const Offset(
                                                                            0,
                                                                            2,
                                                                          ),
                                                                    ),
                                                                  ]
                                                                : null,
                                                          ),
                                                          child: Row(
                                                            children: [
                                                              Container(
                                                                width: isIOSSheet ? 36 : 40,
                                                                height: isIOSSheet ? 36 : 40,
                                                                decoration: BoxDecoration(
                                                                  color:
                                                                      isIOSSheet
                                                                      ? iosInsetBackground
                                                                      : isDarkMode
                                                                      ? const Color(
                                                                          0xFF27272A,
                                                                        )
                                                                      : const Color(
                                                                          0xFFE4E4E7,
                                                                        ),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        isIOSSheet ? 18 : 12,
                                                                      ),
                                                                  border: isIOSSheet ? null : Border.all(
                                                                    color:
                                                                        isDarkMode
                                                                        ? const Color(
                                                                            0xFF3F3F46,
                                                                          )
                                                                        : const Color(
                                                                            0xFFD4D4D8,
                                                                          ),
                                                                    width: 0.8,
                                                                  ),
                                                                ),
                                                                child: Icon(
                                                                  selectedCategory !=
                                                                          null
                                                                      ? CategoryIconHelper.getMeta(
                                                                          selectedCategory
                                                                              .id,
                                                                          isAr
                                                                              ? selectedCategory
                                                                                    .nameAr
                                                                              : selectedCategory
                                                                                    .nameEn,
                                                                        ).icon
                                                                      : Icons
                                                                            .category_outlined,
                                                                  size: 20,
                                                                  color:
                                                                      isDarkMode
                                                                      ? Colors
                                                                            .white
                                                                      : const Color(
                                                                          0xFF09090B,
                                                                        ),
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                width: 12,
                                                              ),
                                                              Expanded(
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: [
                                                                    Text(
                                                                      catName,
                                                                      style: TextStyle(
                                                                        fontSize:
                                                                            15.5,
                                                                        fontWeight:
                                                                            selectedCategory !=
                                                                                null
                                                                            ? FontWeight.w700
                                                                            : FontWeight.w500,
                                                                        color:
                                                                            selectedCategory !=
                                                                                null
                                                                            ? (isDarkMode
                                                                                  ? Colors.white
                                                                                  : Colors.black)
                                                                            : (isDarkMode
                                                                                  ? Colors.grey[400]
                                                                                  : Colors.grey[500]),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                              Icon(
                                                                appForwardIconOf(
                                                                  context,
                                                                ),
                                                                size: 24,
                                                                color: isGlass
                                                                    ? (isDarkMode
                                                                          ? Colors.white.withValues(
                                                                              alpha: 0.45,
                                                                            )
                                                                          : Colors.black.withValues(
                                                                              alpha: 0.35,
                                                                            ))
                                                                    : (isDarkMode
                                                                          ? Colors.grey[400]
                                                                          : Colors.grey[500]),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),

                                                      const SizedBox(
                                                        height: 14,
                                                      ),

                                                      // Wallet Account Selector Card (Tap opens picker bottom sheet)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 4,
                                                              right: 4,
                                                              bottom: 7,
                                                            ),
                                                        child: Text(
                                                          context.l10n.account,
                                                          style: TextStyle(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isDarkMode
                                                                ? Colors
                                                                      .grey[400]
                                                                : Colors
                                                                      .grey[600],
                                                          ),
                                                        ),
                                                      ),
                                                      InkWell(
                                                        onTap: () =>
                                                            openWalletPicker(
                                                              'single',
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              isIOSSheet ? 16 : 18,
                                                            ),
                                                        child: Container(
                                                          padding:
                                                              EdgeInsets.symmetric(
                                                                horizontal: 16,
                                                                vertical: isIOSSheet ? 11 : 14,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: isIOSSheet
                                                                ? iosCardBackground
                                                                : isGlass
                                                                ? (isDarkMode
                                                                      ? Colors.white.withValues(
                                                                          alpha:
                                                                              0.07,
                                                                        )
                                                                      : Colors.white.withValues(
                                                                          alpha:
                                                                              0.52,
                                                                        ))
                                                                : (isDarkMode
                                                                      ? const Color(
                                                                          0xFF18181B,
                                                                        )
                                                                      : const Color(
                                                                          0xFFF4F4F5,
                                                                        )),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  isIOSSheet ? 16 : 18,
                                                                ),
                                                            border: isIOSSheet ? null : Border.all(
                                                              color: isGlass
                                                                  ? (isDarkMode
                                                                        ? Colors.white.withValues(
                                                                            alpha:
                                                                                0.12,
                                                                          )
                                                                        : Colors.white.withValues(
                                                                            alpha:
                                                                                0.85,
                                                                          ))
                                                                  : (isDarkMode
                                                                        ? const Color(
                                                                            0xFF27272A,
                                                                          )
                                                                        : const Color(
                                                                            0xFFE4E4E7,
                                                                          )),
                                                              width: isGlass
                                                                  ? 0.8
                                                                  : 1.0,
                                                            ),
                                                            boxShadow: isGlass
                                                                ? [
                                                                    BoxShadow(
                                                                      color: Colors.black.withValues(
                                                                        alpha:
                                                                            isDarkMode
                                                                            ? 0.12
                                                                            : 0.03,
                                                                      ),
                                                                      blurRadius:
                                                                          8,
                                                                      offset:
                                                                          const Offset(
                                                                            0,
                                                                            2,
                                                                          ),
                                                                    ),
                                                                  ]
                                                                : null,
                                                          ),
                                                          child: Row(
                                                            children: [
                                                              Container(
                                                                width: isIOSSheet ? 36 : 40,
                                                                height: isIOSSheet ? 36 : 40,
                                                                decoration: BoxDecoration(
                                                                  color: isIOSSheet
                                                                      ? iosInsetBackground
                                                                      : isGlass
                                                                      ? (isDarkMode
                                                                            ? Colors.white.withValues(
                                                                                alpha: 0.10,
                                                                              )
                                                                            : Colors.black.withValues(
                                                                                alpha: 0.05,
                                                                              ))
                                                                      : (isDarkMode
                                                                            ? const Color(
                                                                                0xFF27272A,
                                                                              )
                                                                            : const Color(
                                                                                0xFFE4E4E7,
                                                                              )),
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        isIOSSheet ? 18 : 12,
                                                                      ),
                                                                ),
                                                                child: Icon(
                                                                  selectedAccount
                                                                      .icon,
                                                                  size: 21,
                                                                  color:
                                                                      isDarkMode
                                                                      ? Colors
                                                                            .white
                                                                      : Colors
                                                                            .black,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                width: 12,
                                                              ),
                                                              Expanded(
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: [
                                                                    Text(
                                                                      selectedAccount
                                                                          .name,
                                                                      style: TextStyle(
                                                                        fontSize:
                                                                            15.5,
                                                                        fontWeight:
                                                                            FontWeight.w700,
                                                                        color:
                                                                            isDarkMode
                                                                            ? Colors.white
                                                                            : Colors.black,
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                              Icon(
                                                                appForwardIconOf(
                                                                  context,
                                                                ),
                                                                size: 24,
                                                                color: isGlass
                                                                    ? (isDarkMode
                                                                          ? Colors.white.withValues(
                                                                              alpha: 0.45,
                                                                            )
                                                                          : Colors.black.withValues(
                                                                              alpha: 0.35,
                                                                            ))
                                                                    : (isDarkMode
                                                                          ? Colors.grey[400]
                                                                          : Colors.grey[500]),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),

                                        const SizedBox(height: 14),

                                        if (isAssetOperatingMode) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 4,
                                              right: 4,
                                              bottom: 7,
                                            ),
                                            child: Text(
                                              context.l10n.title2,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                color: isDarkMode
                                                    ? Colors.grey[400]
                                                    : Colors.grey[600],
                                              ),
                                            ),
                                          ),
                                          ListenableBuilder(
                                            listenable: titleFocusNode,
                                            builder: (context, _) {
                                              final typeAccent = isIncome
                                                  ? (isDarkMode
                                                        ? const Color(
                                                            0xFF10B981,
                                                          )
                                                        : const Color(
                                                            0xFF059669,
                                                          ))
                                                  : (isDarkMode
                                                        ? const Color(
                                                            0xFFEF4444,
                                                          )
                                                        : const Color(
                                                            0xFFDC2626,
                                                          ));
                                              return AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 160,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 11,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: isGlass
                                                      ? (isDarkMode
                                                            ? Colors.white
                                                                  .withValues(
                                                                    alpha: 0.08,
                                                                  )
                                                            : Colors.white
                                                                  .withValues(
                                                                    alpha: 0.78,
                                                                  ))
                                                      : (isDarkMode
                                                            ? const Color(
                                                                0xFF1C1C20,
                                                              )
                                                            : Colors.white),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                  border: Border.all(
                                                    color: isDarkMode
                                                        ? const Color(
                                                            0xFF2C2C34,
                                                          )
                                                        : const Color(
                                                            0xFFE5E7EB,
                                                          ),
                                                    width: 1.0,
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 36,
                                                      height: 36,
                                                      decoration: BoxDecoration(
                                                        color: typeAccent
                                                            .withValues(
                                                              alpha: 0.11,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              10,
                                                            ),
                                                      ),
                                                      child: Icon(
                                                        Icons.edit_note_rounded,
                                                        size: 20,
                                                        color: typeAccent,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: TextField(
                                                        controller:
                                                            titleController,
                                                        focusNode:
                                                            titleFocusNode,
                                                        keyboardAppearance:
                                                            isDarkMode
                                                            ? Brightness.dark
                                                            : Brightness.light,
                                                        style: TextStyle(
                                                          fontFamily: inputFontFamily,
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: isDarkMode
                                                              ? Colors.white
                                                              : Colors.black,
                                                        ),
                                                        decoration: InputDecoration(
                                                          filled: false,
                                                          fillColor: Colors
                                                              .transparent,
                                                          hintText: context
                                                              .l10n
                                                              .title,
                                                          hintStyle: TextStyle(
                                                            fontFamily: inputFontFamily,
                                                            fontSize: 14.5,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: isDarkMode
                                                                ? Colors
                                                                      .grey[500]
                                                                : Colors
                                                                      .grey[400],
                                                          ),
                                                          border:
                                                              InputBorder.none,
                                                          focusedBorder:
                                                              InputBorder.none,
                                                          enabledBorder:
                                                              InputBorder.none,
                                                          errorBorder:
                                                              InputBorder.none,
                                                          disabledBorder:
                                                              InputBorder.none,
                                                          isDense: true,
                                                          contentPadding:
                                                              EdgeInsets.zero,
                                                        ),
                                                      ),
                                                    ),
                                                    ValueListenableBuilder<
                                                      TextEditingValue
                                                    >(
                                                      valueListenable:
                                                          titleController,
                                                      builder: (context, val, _) {
                                                        if (val.text.isEmpty) {
                                                          return const SizedBox.shrink();
                                                        }
                                                        return GestureDetector(
                                                          onTap: () {
                                                            titleController
                                                                .clear();
                                                          },
                                                          child: Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  left: 6,
                                                                ),
                                                            child: Icon(
                                                              isIOSSheet
                                                                  ? CupertinoIcons.clear_circled_solid
                                                                  : Icons.cancel_rounded,
                                                              size: 19,
                                                              color: isDarkMode
                                                                  ? Colors
                                                                        .grey[500]
                                                                  : Colors
                                                                        .grey[400],
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                          const SizedBox(height: 10),
                                          ValueListenableBuilder<
                                            TextEditingValue
                                          >(
                                            valueListenable: titleController,
                                            builder: (context, val, _) {
                                              final suggestions =
                                                  _assetTitleSuggestions(
                                                    context,
                                                    assetAcc.propertyCategory,
                                                    isIncome,
                                                  );
                                              return Wrap(
                                                spacing: 8,
                                                runSpacing: 8,
                                                children: [
                                                  for (final label
                                                      in suggestions)
                                                    Builder(
                                                      builder: (context) {
                                                        final isSelected =
                                                            val.text.trim() ==
                                                            label;
                                                        return GestureDetector(
                                                          onTap: () {
                                                            if (isSelected) {
                                                              titleController
                                                                  .clear();
                                                            } else {
                                                              titleController
                                                                      .text =
                                                                  label;
                                                              titleController
                                                                      .selection =
                                                                  TextSelection.collapsed(
                                                                    offset: label
                                                                        .length,
                                                                  );
                                                            }
                                                          },
                                                          child: AnimatedContainer(
                                                            duration:
                                                                const Duration(
                                                                  milliseconds:
                                                                      150,
                                                                ),
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      12,
                                                                  vertical: 7,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: isSelected
                                                                  ? (isDarkMode
                                                                        ? Colors
                                                                              .white
                                                                        : const Color(
                                                                            0xFF111111,
                                                                          ))
                                                                  : (isDarkMode
                                                                        ? const Color(
                                                                            0xFF1E1E22,
                                                                          )
                                                                        : const Color(
                                                                            0xFFF3F4F6,
                                                                          )),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    12,
                                                                  ),
                                                              border: Border.all(
                                                                color:
                                                                    isSelected
                                                                    ? Colors
                                                                          .transparent
                                                                    : (isDarkMode
                                                                          ? Colors.white.withValues(
                                                                              alpha: 0.08,
                                                                            )
                                                                          : const Color(
                                                                              0xFFE5E7EB,
                                                                            )),
                                                              ),
                                                            ),
                                                            child: Text(
                                                              label,
                                                              style: TextStyle(
                                                                fontSize: 12.5,
                                                                fontWeight:
                                                                    isSelected
                                                                    ? FontWeight
                                                                          .w700
                                                                    : FontWeight
                                                                          .w600,
                                                                color:
                                                                    isSelected
                                                                    ? (isDarkMode
                                                                          ? Colors.black
                                                                          : Colors.white)
                                                                    : (isDarkMode
                                                                          ? Colors.grey[300]
                                                                          : const Color(
                                                                              0xFF374151,
                                                                            )),
                                                              ),
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                ],
                                              );
                                            },
                                          ),
                                          const SizedBox(height: 14),
                                        ],

                                        const SizedBox(height: 14),

                                        // Note / Description Input Field (hidden for asset operating mode)
                                        if (!isAssetOperatingMode) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 4,
                                              right: 4,
                                              bottom: 7,
                                            ),
                                            child: Text(
                                              context.l10n.noteDescription,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600,
                                                color: isDarkMode
                                                    ? Colors.grey[400]
                                                    : Colors.grey[600],
                                              ),
                                            ),
                                          ),
                                          Builder(
                                            builder: (context) {
                                              final typeAccent = isIncome
                                                  ? (isDarkMode
                                                        ? const Color(
                                                            0xFF10B981,
                                                          )
                                                        : const Color(
                                                            0xFF059669,
                                                          ))
                                                  : (isDarkMode
                                                        ? const Color(
                                                            0xFFEF4444,
                                                          )
                                                        : const Color(
                                                            0xFFDC2626,
                                                          ));
                                              return Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 11,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: isIOSSheet
                                                      ? iosCardBackground
                                                      : isGlass
                                                      ? (isDarkMode
                                                            ? Colors.white
                                                                  .withValues(
                                                                    alpha: 0.08,
                                                                  )
                                                            : Colors.white
                                                                  .withValues(
                                                                    alpha: 0.78,
                                                                  ))
                                                      : (isDarkMode
                                                            ? const Color(
                                                                0xFF1C1C20,
                                                              )
                                                            : Colors.white),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                  border: isIOSSheet
                                                      ? null
                                                      : Border.all(
                                                    color: isDarkMode
                                                        ? const Color(
                                                            0xFF2C2C34,
                                                          )
                                                        : const Color(
                                                            0xFFE5E7EB,
                                                          ),
                                                    width: 1.0,
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 36,
                                                      height: 36,
                                                      decoration: BoxDecoration(
                                                        color: isIOSSheet
                                                            ? iosInsetBackground
                                                            : typeAccent.withValues(
                                                                alpha: 0.11,
                                                              ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              isIOSSheet ? 18 : 10,
                                                            ),
                                                      ),
                                                      child: Icon(
                                                        Icons.edit_note_rounded,
                                                        size: 20,
                                                        color: isIOSSheet
                                                            ? (isDarkMode
                                                                  ? const Color(0xFFE4E4E7)
                                                                  : const Color(0xFF27272A))
                                                            : typeAccent,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: isIOSSheet
                                                          ? CupertinoTextField(
                                                              controller: descriptionController,
                                                              focusNode: descriptionFocusNode,
                                                              onChanged: _onDescriptionChanged,
                                                              keyboardAppearance: isDarkMode
                                                                  ? Brightness.dark
                                                                  : Brightness.light,
                                                              textInputAction: TextInputAction.done,
                                                              padding: EdgeInsets.zero,
                                                              decoration: null,
                                                              cursorColor: isDarkMode
                                                                  ? Colors.white
                                                                  : const Color(0xFF09090B),
                                                              clearButtonMode: OverlayVisibilityMode.never,
                                                              style: TextStyle(
                                                                fontFamily: inputFontFamily,
                                                                fontSize: 16,
                                                                fontWeight: FontWeight.w400,
                                                                color: isDarkMode
                                                                    ? Colors.white
                                                                    : const Color(0xFF09090B),
                                                              ),
                                                              placeholder: context.l10n.noteDescriptionOptional,
                                                              placeholderStyle: TextStyle(
                                                                fontFamily: inputFontFamily,
                                                                fontSize: 15.5,
                                                                color: isDarkMode
                                                                    ? const Color(0xFF9898A2)
                                                                    : const Color(0xFF8E8E93),
                                                              ),
                                                            )
                                                          : TextField(
                                                        controller:
                                                            descriptionController,
                                                        focusNode:
                                                            descriptionFocusNode,
                                                        onChanged: _onDescriptionChanged,
                                                        keyboardAppearance:
                                                            isDarkMode
                                                            ? Brightness.dark
                                                            : Brightness.light,
                                                        style: TextStyle(
                                                          fontFamily: inputFontFamily,
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: isDarkMode
                                                              ? Colors.white
                                                              : Colors.black,
                                                        ),
                                                        decoration: InputDecoration(
                                                          filled: false,
                                                          fillColor: Colors
                                                              .transparent,
                                                          hintText: context
                                                              .l10n
                                                              .noteDescriptionOptional,
                                                          hintStyle: TextStyle(
                                                            fontFamily: inputFontFamily,
                                                            fontSize: 14.5,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: isDarkMode
                                                                ? Colors
                                                                      .grey[500]
                                                                : Colors
                                                                      .grey[400],
                                                          ),
                                                          border:
                                                              InputBorder.none,
                                                          focusedBorder:
                                                              InputBorder.none,
                                                          enabledBorder:
                                                              InputBorder.none,
                                                          errorBorder:
                                                              InputBorder.none,
                                                          disabledBorder:
                                                              InputBorder.none,
                                                          isDense: true,
                                                          contentPadding:
                                                              EdgeInsets.zero,
                                                        ),
                                                      ),
                                                    ),
                                                    ValueListenableBuilder<
                                                      TextEditingValue
                                                    >(
                                                      valueListenable:
                                                          descriptionController,
                                                      builder: (context, val, _) {
                                                        if (val.text.isEmpty) {
                                                          return const SizedBox.shrink();
                                                        }
                                                        return GestureDetector(
                                                          onTap: () {
                                                            descriptionController.clear();
                                                            _onDescriptionChanged('');
                                                          },
                                                          child: Padding(
                                                            padding:
                                                                const EdgeInsets.only(
                                                                  left: 6,
                                                                  right: 2,
                                                                ),
                                                            child: Icon(
                                                              Icons
                                                                  .cancel_rounded,
                                                              size: 19,
                                                              color: isDarkMode
                                                                  ? Colors
                                                                        .grey[500]
                                                                  : Colors
                                                                        .grey[400],
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),

                                          _buildDescriptionSuggestions(
                                            isIOSSheet,
                                            isDarkMode,
                                            inputFontFamily,
                                          ),

                                          const SizedBox(height: 14),
                                        ],

                                        // Date Selector Field (Replaces bottom button, defaults to 'النهارده' / Today)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 4,
                                            right: 4,
                                            bottom: 7,
                                          ),
                                          child: Text(
                                            context.l10n.date,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: isDarkMode
                                                  ? Colors.grey[400]
                                                  : Colors.grey[600],
                                            ),
                                          ),
                                        ),
                                        Builder(
                                          builder: (btnContext) {
                                            return Material(
                                              color: Colors.transparent,
                                              child: InkWell(
                                                onTap: () async {
                                                  FocusScope.of(
                                                    context,
                                                  ).unfocus();
                                                  HapticFeedback.selectionClick();
                                                  final picked =
                                                      await _showFloatingDatePicker(
                                                        context: btnContext,
                                                        initialDate:
                                                            selectedDate,
                                                        isDarkMode: isDarkMode,
                                                        isAr: isAr,
                                                        themeColor:
                                                            neutralColor,
                                                      );
                                                  if (picked != null) {
                                                    setState(() {
                                                      selectedDate = picked;
                                                    });
                                                  }
                                                },
                                                borderRadius:
                                                    BorderRadius.circular(isIOSSheet ? 16 : 18),
                                                child: Container(
                                                  padding:
                                                      EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: isIOSSheet ? 11 : 14,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: isIOSSheet
                                                        ? iosCardBackground
                                                        : isGlass
                                                        ? (isDarkMode
                                                              ? Colors.white
                                                                    .withValues(
                                                                      alpha:
                                                                          0.07,
                                                                    )
                                                              : Colors.white
                                                                    .withValues(
                                                                      alpha:
                                                                          0.52,
                                                                    ))
                                                        : (isDarkMode
                                                              ? const Color(
                                                                  0xFF18181B,
                                                                )
                                                              : const Color(
                                                                  0xFFF4F4F5,
                                                                )),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          isIOSSheet ? 16 : 18,
                                                        ),
                                                    border: isIOSSheet ? null : Border.all(
                                                      color: isGlass
                                                          ? (isDarkMode
                                                                ? Colors.white
                                                                      .withValues(
                                                                        alpha:
                                                                            0.12,
                                                                      )
                                                                : Colors.white
                                                                      .withValues(
                                                                        alpha:
                                                                            0.85,
                                                                      ))
                                                          : (isDarkMode
                                                                ? const Color(
                                                                    0xFF27272A,
                                                                  )
                                                                : const Color(
                                                                    0xFFE4E4E7,
                                                                  )),
                                                      width: isGlass
                                                          ? 0.8
                                                          : 1.0,
                                                    ),
                                                    boxShadow: isGlass
                                                        ? [
                                                            BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withValues(
                                                                    alpha:
                                                                        isDarkMode
                                                                        ? 0.12
                                                                        : 0.03,
                                                                  ),
                                                              blurRadius: 8,
                                                              offset:
                                                                  const Offset(
                                                                    0,
                                                                    2,
                                                                  ),
                                                            ),
                                                          ]
                                                        : null,
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      if (isIOSSheet)
                                                        Container(
                                                          width: 36,
                                                          height: 36,
                                                          decoration: BoxDecoration(
                                                            color: iosInsetBackground,
                                                            shape: BoxShape.circle,
                                                          ),
                                                          child: Icon(
                                                            CupertinoIcons.calendar,
                                                            size: 20,
                                                            color: isDarkMode
                                                                ? const Color(0xFFE4E4E7)
                                                                : const Color(0xFF27272A),
                                                          ),
                                                        )
                                                      else
                                                        Icon(
                                                          Icons.calendar_month_outlined,
                                                          size: 24,
                                                          color: isDarkMode
                                                              ? Colors.grey[300]
                                                              : Colors.grey[700],
                                                        ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Text(
                                                          context.l10n.pickDate,
                                                          style: TextStyle(
                                                            fontSize: 15.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isDarkMode
                                                                ? Colors.white
                                                                : Colors
                                                                      .black87,
                                                            letterSpacing: -0.2,
                                                          ),
                                                        ),
                                                      ),
                                                      Builder(
                                                        builder: (pillContext) {
                                                          return InkWell(
                                                            onTap: () async {
                                                              FocusScope.of(
                                                                context,
                                                              ).unfocus();
                                                              HapticFeedback.selectionClick();
                                                              final picked = await _showFloatingDatePicker(
                                                                context:
                                                                    pillContext,
                                                                initialDate:
                                                                    selectedDate,
                                                                isDarkMode:
                                                                    isDarkMode,
                                                                isAr: isAr,
                                                                themeColor:
                                                                    neutralColor,
                                                              );
                                                              if (picked !=
                                                                  null) {
                                                                setState(() {
                                                                  selectedDate =
                                                                      picked;
                                                                });
                                                              }
                                                            },
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  16,
                                                                ),
                                                            child: Container(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        14,
                                                                    vertical: 7,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color: isIOSSheet
                                                                    ? iosInsetBackground
                                                                    : isGlass
                                                                    ? (isDarkMode
                                                                          ? Colors.white.withValues(
                                                                              alpha: 0.10,
                                                                            )
                                                                          : Colors.white.withValues(
                                                                              alpha: 0.70,
                                                                            ))
                                                                    : (isDarkMode
                                                                          ? const Color(
                                                                              0xFF27272A,
                                                                            )
                                                                          : const Color(
                                                                              0xFFE4E4E7,
                                                                            )),
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      16,
                                                                    ),
                                                                border: isIOSSheet ? null : Border.all(
                                                                  color: isGlass
                                                                      ? (isDarkMode
                                                                            ? Colors.white.withValues(
                                                                                alpha: 0.16,
                                                                              )
                                                                            : Colors.white.withValues(
                                                                                alpha: 0.90,
                                                                              ))
                                                                      : (isDarkMode
                                                                            ? Colors.white.withValues(
                                                                                alpha: 0.08,
                                                                              )
                                                                            : Colors.black.withValues(
                                                                                alpha: 0.06,
                                                                              )),
                                                                  width: isGlass
                                                                      ? 0.8
                                                                      : 1.0,
                                                                ),
                                                                boxShadow:
                                                                    isIOSSheet ? null : isGlass
                                                                    ? [
                                                                        BoxShadow(
                                                                          color: Colors.black.withValues(
                                                                            alpha:
                                                                                isDarkMode
                                                                                ? 0.10
                                                                                : 0.03,
                                                                          ),
                                                                          blurRadius:
                                                                              4,
                                                                          offset: const Offset(
                                                                            0,
                                                                            1,
                                                                          ),
                                                                        ),
                                                                      ]
                                                                    : null,
                                                              ),
                                                              child: Row(
                                                                mainAxisSize:
                                                                    MainAxisSize
                                                                        .min,
                                                                children: [
                                                                  Text(
                                                                    DateFormat(
                                                                      'd MMM yyyy',
                                                                      isAr
                                                                          ? 'ar'
                                                                          : 'en',
                                                                    ).format(
                                                                      selectedDate,
                                                                    ),
                                                                    style: TextStyle(
                                                                      fontSize:
                                                                          13.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      color:
                                                                          isDarkMode
                                                                          ? Colors.white
                                                                          : Colors.black87,
                                                                      letterSpacing:
                                                                          -0.2,
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        if (widget.editing != null &&
                                            widget.homeState != null) ...[
                                          const SizedBox(height: 18),
                                          SizedBox(
                                            width: double.infinity,
                                            child: OutlinedButton.icon(
                                              key: const Key(
                                                'edit_tx_delete_btn',
                                              ),
                                              onPressed: isSubmitting
                                                  ? null
                                                  : () async {
                                                      bool confirmed = false;
                                                      if (Platform.isIOS) {
                                                        await NeoAlertDialog.show(
                                                          context: context,
                                                          title: context
                                                              .l10n
                                                              .deleteTransaction,
                                                          message: isAdjustment
                                                              ? (widget.editing!.isTransfer
                                                                    ? (isAr
                                                                          ? 'حذف العملية هيشيل المبلغ من الحساب الجديد ويرجّعه لحساب المصدر. تكمل؟'
                                                                          : 'Deleting this entry removes the amount from the new account and returns it to the source account. Continue?')
                                                                    : (isAr
                                                                          ? 'حذف العملية هيعكس تأثيرها على رصيد الحساب الحالي. تكمل؟'
                                                                          : 'Deleting this entry reverses its effect on the account balance. Continue?'))
                                                              : context.l10n
                                                                    .confirmDeleteTransaction(
                                                                      widget
                                                                          .editing!
                                                                          .title,
                                                                    ),
                                                          isDark: isDarkMode,
                                                          actions: [
                                                            DialogAction(
                                                              title: context
                                                                  .l10n
                                                                  .cancel,
                                                              role:
                                                                  DialogActionRole
                                                                      .cancel,
                                                              onPressed: () {},
                                                            ),
                                                            DialogAction(
                                                              title: context
                                                                  .l10n
                                                                  .delete,
                                                              role:
                                                                  DialogActionRole
                                                                      .destructive,
                                                              onPressed: () =>
                                                                  confirmed =
                                                                      true,
                                                            ),
                                                          ],
                                                        );
                                                      } else {
                                                        final res = await showDialog<bool>(
                                                          context: context,
                                                          builder: (dlgCtx) => AlertDialog(
                                                            title: Text(
                                                              context
                                                                  .l10n
                                                                  .deleteTransaction,
                                                            ),
                                                            content: Text(
                                                              isAdjustment
                                                                  ? (widget.editing!.isTransfer
                                                                        ? (isAr
                                                                              ? 'حذف العملية هيشيل المبلغ من الحساب الجديد ويرجّعه لحساب المصدر. تكمل؟'
                                                                              : 'Deleting this entry removes the amount from the new account and returns it to the source account. Continue?')
                                                                        : (isAr
                                                                              ? 'حذف العملية هيعكس تأثيرها على رصيد الحساب الحالي. تكمل؟'
                                                                              : 'Deleting this entry reverses its effect on the account balance. Continue?'))
                                                                  : context.l10n
                                                                        .confirmDeleteTransaction(
                                                                          widget
                                                                              .editing!
                                                                              .title,
                                                                        ),
                                                            ),
                                                            actions: [
                                                              TextButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      dlgCtx,
                                                                      false,
                                                                    ),
                                                                child: Text(
                                                                  context
                                                                      .l10n
                                                                      .cancel,
                                                                ),
                                                              ),
                                                              TextButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      dlgCtx,
                                                                      true,
                                                                    ),
                                                                child: Text(
                                                                  context
                                                                      .l10n
                                                                      .delete,
                                                                  style: const TextStyle(
                                                                    color: Color(
                                                                      0xFFF43F5E,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                        confirmed = res == true;
                                                      }
                                                      if (confirmed &&
                                                          mounted) {
                                                        setState(
                                                          () => isSubmitting =
                                                              true,
                                                        );
                                                        await widget.homeState!
                                                            ._deleteTransaction(
                                                              widget.editing!,
                                                            );
                                                        if (context.mounted) {
                                                          Navigator.pop(
                                                            context,
                                                          );
                                                        }
                                                      }
                                                    },
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: isIOSSheet
                                                    ? (isDarkMode
                                                        ? const Color(0xFFFF6961)
                                                        : const Color(0xFFCC3038))
                                                    : const Color(0xFFF43F5E),
                                                backgroundColor: isIOSSheet
                                                    ? iosCardBackground
                                                    : null,
                                                side: BorderSide(
                                                  color: isIOSSheet ? Colors.transparent : const Color(
                                                    0xFFF43F5E,
                                                  ).withValues(alpha: 0.35),
                                                ),
                                                padding:
                                                    EdgeInsets.symmetric(
                                                      vertical: isIOSSheet ? 7 : 14,
                                                    ),
                                                minimumSize: isIOSSheet ? const Size(0, 40) : null,
                                                tapTargetSize: isIOSSheet ? MaterialTapTargetSize.shrinkWrap : null,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(isIOSSheet ? 14 : 16),
                                                ),
                                              ),
                                              icon: const Icon(
                                                CupertinoIcons.trash,
                                                size: 18,
                                              ),
                                              label: Text(
                                                context.l10n.deleteTransaction,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: isIOSSheet ? FontWeight.w600 : FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 56),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                        // ─── PAGE 1: SECONDARY SUB-PAGE (CATEGORY OR WALLET) ───
                        if (secondaryPageType == 'category')
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Top Bar (Category) - Fixed
                              Padding(
                                padding: EdgeInsets.only(
                                  top: isPage
                                      ? 14.0
                                      : (isIOSSheet ? 12.0 : 8.0),
                                  bottom: 8.0,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    // Back Button (←)
                                    if (isIOSSheet)
                                      GlassButton(
                                        width: 44,
                                        height: 44,
                                        shape: const LiquidOval(),
                                        useOwnLayer: true,
                                        quality: GlassQuality.premium,
                                        settings: isDarkMode
                                            ? LiquidGlassSettings.ios27Dark
                                                  .copyWith(
                                                    glassColor: const Color(
                                                      0x18FFFFFF,
                                                    ),
                                                    frostOpacity: 0.65,
                                                  )
                                            : LiquidGlassSettings.ios27Light
                                                  .copyWith(
                                                    glassColor: const Color(
                                                      0x80F8F8F8,
                                                    ),
                                                    frostOpacity: 0.65,
                                                  ),
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          returnToPage0();
                                        },
                                        icon: Icon(
                                          appBackIcon(
                                            isIOS: isIOSSheet,
                                            isRtl: isAr,
                                          ),
                                          size: 22,
                                          color: isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF18181B),
                                        ),
                                      )
                                    else
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            returnToPage0();
                                          },
                                          borderRadius: BorderRadius.circular(
                                            21,
                                          ),
                                          child: Container(
                                            height: 42,
                                            width: 42,
                                            decoration: BoxDecoration(
                                              color: isDarkMode
                                                  ? const Color(0xFF18181B)
                                                  : const Color(0xFFF4F4F5),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isDarkMode
                                                    ? const Color(0xFF27272A)
                                                    : const Color(0xFFE4E4E7),
                                              ),
                                            ),
                                            child: Icon(
                                              appBackIcon(
                                                isIOS: isIOSSheet,
                                                isRtl: isAr,
                                              ),
                                              size: 21,
                                              color: isDarkMode
                                                  ? Colors.white70
                                                  : Colors.black87,
                                            ),
                                          ),
                                        ),
                                      ),

                                    // Title: Select Category
                                    Text(
                                      context.l10n.selectCategory3,
                                      style: TextStyle(
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                        color: isDarkMode
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                    ),

                                    // Balanced spacer
                                    const SizedBox(width: 42),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 8),

                              // Scrollable Content & Floating Add Button
                              Expanded(
                                child: Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    Positioned.fill(
                                      child: SingleChildScrollView(
                                        physics: const BouncingScrollPhysics(),
                                        padding: const EdgeInsets.only(
                                          bottom: 80,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            SizedBox(
                                              height: isIOSSheet ? 50 : null,
                                              child: AppAdaptiveSearchField(
                                              centerContent: isIOSSheet,
                                              controller:
                                                  categorySearchController,
                                              focusNode:
                                                  categorySearchFocusNode,
                                              placeholder: context
                                                  .l10n
                                                  .searchCategories2,
                                              backgroundColor: isIOSSheet
                                                  ? iosCardBackground
                                                  : isDarkMode
                                                  ? const Color(0xFF1F1F26)
                                                  : const Color(0xFFF4F4F5),
                                              textColor: isDarkMode
                                                  ? Colors.white
                                                  : const Color(0xFF09090B),
                                              hintColor: isDarkMode
                                                  ? const Color(0xFF9898A2)
                                                  : const Color(0xFF8E8E93),
                                              border: isIOSSheet
                                                  ? Border.all(
                                                      color: Colors.transparent,
                                                      width: 0,
                                                    )
                                                  : Border.all(
                                                color: isDarkMode
                                                    ? Colors.white.withValues(
                                                        alpha: 0.14,
                                                      )
                                                    : Colors.black.withValues(
                                                        alpha: 0.08,
                                                      ),
                                                width: 1,
                                              ),
                                              onChanged: (value) {
                                                setState(
                                                  () => categorySearchQuery =
                                                      value,
                                                );
                                              },
                                              ),
                                            ),

                                            // Grouped Categories Cards (Matching Categories Management screen)
                                            const SizedBox(height: 14),
                                            Builder(
                                              builder: (context) {
                                                final q = categorySearchQuery
                                                    .trim()
                                                    .toLowerCase();
                                                final validGroupIds = _sheetGroups
                                                    .map((g) => g.id)
                                                    .toSet();
                                                final ungroupedCats =
                                                    filteredCategories.where((
                                                      c,
                                                    ) {
                                                      final gid =
                                                          _sheetCategoryGroupMap[c
                                                              .id];
                                                      final matchesQuery =
                                                          q.isEmpty ||
                                                          c.nameAr
                                                              .toLowerCase()
                                                              .contains(q) ||
                                                          c.nameEn
                                                              .toLowerCase()
                                                              .contains(q);
                                                      return (gid == null ||
                                                              !validGroupIds
                                                                  .contains(
                                                                    gid,
                                                                  )) &&
                                                          matchesQuery;
                                                    }).toList();

                                                final matchingGroups =
                                                    <
                                                      ({
                                                        CategoryGroup group,
                                                        List<Category> cats,
                                                      })
                                                    >[];
                                                for (final g in _sheetGroups) {
                                                  final groupNameMatches =
                                                      q.isNotEmpty &&
                                                      (g
                                                              .localizedName(
                                                                isAr,
                                                              )
                                                              .toLowerCase()
                                                              .contains(q) ||
                                                          g.name
                                                              .toLowerCase()
                                                              .contains(q));
                                                  final catsInGroup =
                                                      filteredCategories.where((
                                                        c,
                                                      ) {
                                                        if (_sheetCategoryGroupMap[c
                                                                .id] !=
                                                            g.id) {
                                                          return false;
                                                        }
                                                        if (q.isEmpty ||
                                                            groupNameMatches) {
                                                          return true;
                                                        }
                                                        return c.nameAr
                                                                .toLowerCase()
                                                                .contains(q) ||
                                                            c.nameEn
                                                                .toLowerCase()
                                                                .contains(q);
                                                      }).toList();
                                                  if (catsInGroup.isNotEmpty) {
                                                    matchingGroups.add((
                                                      group: g,
                                                      cats: catsInGroup,
                                                    ));
                                                  }
                                                }

                                                final usage = isIncome
                                                    ? _incomeCategoryUsage
                                                    : _expenseCategoryUsage;
                                                final mostUsed = q.isEmpty &&
                                                        !isTransfer
                                                    ? (filteredCategories
                                                          .where((c) =>
                                                              (usage[c.id] ?? 0) > 0)
                                                          .toList()
                                                        ..sort((a, b) {
                                                          final byCount =
                                                              (usage[b.id] ?? 0)
                                                                  .compareTo(
                                                                    usage[a.id] ?? 0,
                                                                  );
                                                          return byCount != 0
                                                              ? byCount
                                                              : a.id.compareTo(b.id);
                                                        }))
                                                        .take(6)
                                                        .toList()
                                                    : <Category>[];

                                                if (matchingGroups.isEmpty &&
                                                    ungroupedCats.isEmpty) {
                                                  return Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 40,
                                                        ),
                                                    alignment: Alignment.center,
                                                    child: Column(
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .category_outlined,
                                                          size: 44,
                                                          color: isDarkMode
                                                              ? const Color(
                                                                  0xFF3F3F46,
                                                                )
                                                              : const Color(
                                                                  0xFFE4E4E7,
                                                                ),
                                                        ),
                                                        const SizedBox(
                                                          height: 12,
                                                        ),
                                                        Text(
                                                          q.isNotEmpty
                                                              ? context
                                                                    .l10n
                                                                    .noMatchingCategoriesFound
                                                              : (_allCategories.isEmpty &&
                                                                        (widget.homeState?._isOffline ??
                                                                            false)
                                                                    ? (isAr
                                                                          ? 'لا توجد تصنيفات محفوظة دون اتصال'
                                                                          : 'No saved categories available offline')
                                                                    : context
                                                                          .l10n
                                                                          .noCategoriesAvailable2),
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isDarkMode
                                                                ? const Color(
                                                                    0xFFA1A1AA,
                                                                  )
                                                                : const Color(
                                                                    0xFF71717A,
                                                                  ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                }

                                                return Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    if (mostUsed.isNotEmpty) ...[
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 4,
                                                              right: 4,
                                                              bottom: 8,
                                                            ),
                                                        child: Text(
                                                          isAr
                                                              ? 'الأكثر استخدامًا'
                                                              : 'MOST USED',
                                                          style: TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: isDarkMode
                                                                ? Colors.grey[300]
                                                                : Colors.grey[700],
                                                          ),
                                                        ),
                                                      ),
                                                      buildCategoryGroup(mostUsed),
                                                      const SizedBox(height: 20),
                                                    ],
                                                    for (final entry
                                                        in matchingGroups) ...[
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 4,
                                                              right: 4,
                                                              bottom: 8,
                                                            ),
                                                        child: Row(
                                                          children: [
                                                            Container(
                                                              width: 20,
                                                              height: 20,
                                                              decoration: BoxDecoration(
                                                                color: isIOSSheet
                                                                    ? iosInsetBackground
                                                                    : entry.group.color.withValues(
                                                                        alpha: 0.16,
                                                                      ),
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      6,
                                                                    ),
                                                              ),
                                                              child: Icon(
                                                                CategoriesManagementScreen
                                                                        .availableCategoryIcons[entry
                                                                    .group
                                                                    .iconIndex
                                                                    .clamp(
                                                                      0,
                                                                      CategoriesManagementScreen
                                                                              .availableCategoryIcons
                                                                              .length -
                                                                          1,
                                                                    )],
                                                                size: 12,
                                                                color: isIOSSheet
                                                                    ? (isDarkMode
                                                                        ? const Color(0xFFB4B4BC)
                                                                        : const Color(0xFF71717A))
                                                                    : entry.group.color,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 8,
                                                            ),
                                                            Expanded(
                                                              child: Text(
                                                                entry.group
                                                                    .localizedName(
                                                                      isAr,
                                                                    )
                                                                    .toUpperCase(),
                                                                style: TextStyle(
                                                                  fontSize:
                                                                      12.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: isDarkMode
                                                                      ? Colors
                                                                            .grey[300]
                                                                      : Colors
                                                                            .grey[700],
                                                                  letterSpacing:
                                                                      -0.2,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      buildCategoryGroup(
                                                        entry.cats,
                                                      ),
                                                      const SizedBox(
                                                        height: 16,
                                                      ),
                                                    ],
                                                    if (ungroupedCats
                                                        .isNotEmpty) ...[
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 4,
                                                              right: 4,
                                                              bottom: 8,
                                                            ),
                                                        child: Text(
                                                          isAr
                                                              ? 'غير مصنفة'
                                                              : 'UNCATEGORIZED',
                                                          style: TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: isDarkMode
                                                                ? Colors
                                                                      .grey[400]
                                                                : Colors
                                                                      .grey[600],
                                                            letterSpacing: -0.2,
                                                          ),
                                                        ),
                                                      ),
                                                      buildCategoryGroup(
                                                        ungroupedCats,
                                                      ),
                                                    ],
                                                  ],
                                                );
                                              },
                                            ),
                                            const SizedBox(height: 130),
                                          ],
                                        ),
                                      ),
                                    ),

                                    // Floating "Add Category" Button
                                    Positioned(
                                      bottom: 44,
                                      child: isGlass
                                          ? Container(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(
                                                          alpha: isDarkMode
                                                              ? 0.35
                                                              : 0.12,
                                                        ),
                                                    blurRadius: 16,
                                                    offset: const Offset(0, 4),
                                                  ),
                                                ],
                                              ),
                                              child: GlassButton.custom(
                                                height: 46,
                                                shape:
                                                    const LiquidRoundedRectangle(
                                                      borderRadius: 23,
                                                    ),
                                                useOwnLayer: true,
                                                quality: GlassQuality.premium,
                                                stretch: 0.15,
                                                interactionScale: 1.04,
                                                settings: isDarkMode
                                                    ? const LiquidGlassSettings(
                                                        thickness: 28,
                                                        blur: 16,
                                                        refractiveIndex: 1.25,
                                                        lightIntensity: 1.8,
                                                        glassColor: Color(
                                                          0x35FFFFFF,
                                                        ),
                                                      )
                                                    : const LiquidGlassSettings(
                                                        thickness: 28,
                                                        blur: 16,
                                                        refractiveIndex: 1.25,
                                                        lightIntensity: 1.8,
                                                        glassColor: Color(
                                                          0x75FFFFFF,
                                                        ),
                                                      ),
                                                onTap: () {
                                                  HapticFeedback.selectionClick();
                                                  showAddCategoryDialog();
                                                },
                                                child: Center(
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 24,
                                                        ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .center,
                                                      children: [
                                                        Icon(
                                                          Icons.add_rounded,
                                                          size: 21,
                                                          color: isDarkMode
                                                              ? Colors.white
                                                              : Colors.black87,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Text(
                                                          context
                                                              .l10n
                                                              .addCategory2,
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            fontSize: 14.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            height: 1.2,
                                                            color: isDarkMode
                                                                ? Colors.white
                                                                : Colors
                                                                      .black87,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            )
                                          : Material(
                                              color: Colors.transparent,
                                              child: InkWell(
                                                onTap: () {
                                                  HapticFeedback.selectionClick();
                                                  showAddCategoryDialog();
                                                },
                                                borderRadius:
                                                    BorderRadius.circular(23),
                                                child: Container(
                                                  height: 46,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 24,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: neutralColor,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          23,
                                                        ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: isDarkMode
                                                                  ? 0.28
                                                                  : 0.14,
                                                            ),
                                                        blurRadius: 14,
                                                        offset: const Offset(
                                                          0,
                                                          4,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .center,
                                                    children: [
                                                      Icon(
                                                        Icons.add_rounded,
                                                        size: 21,
                                                        color: isDarkMode
                                                            ? Colors.black
                                                            : Colors.white,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        context
                                                            .l10n
                                                            .addCategory2,
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: TextStyle(
                                                          fontSize: 14.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          height: 1.2,
                                                          color: isDarkMode
                                                              ? Colors.black
                                                              : Colors.white,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        else
                          // ─── SECONDARY TAB: WALLET SELECTION (Clean: No Search, No Recently Used) ───
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Top Bar (Wallet) - Fixed
                              Padding(
                                padding: EdgeInsets.only(
                                  top: isPage
                                      ? 14.0
                                      : (isIOSSheet ? 12.0 : 8.0),
                                  bottom: isIOSSheet ? 8.0 : 12.0,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    // Back Button (←)
                                    if (isIOSSheet)
                                      GlassButton(
                                        width: 44,
                                        height: 44,
                                        shape: const LiquidOval(),
                                        useOwnLayer: true,
                                        quality: GlassQuality.premium,
                                        settings: isDarkMode
                                            ? LiquidGlassSettings.ios27Dark
                                                  .copyWith(
                                                    glassColor: const Color(
                                                      0x18FFFFFF,
                                                    ),
                                                    frostOpacity: 0.65,
                                                  )
                                            : LiquidGlassSettings.ios27Light
                                                  .copyWith(
                                                    glassColor: const Color(
                                                      0x80F8F8F8,
                                                    ),
                                                    frostOpacity: 0.65,
                                                  ),
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          returnToPage0();
                                        },
                                        icon: Icon(
                                          appBackIcon(
                                            isIOS: isIOSSheet,
                                            isRtl: isAr,
                                          ),
                                          size: 22,
                                          color: isDarkMode
                                              ? Colors.white
                                              : const Color(0xFF18181B),
                                        ),
                                      )
                                    else
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            returnToPage0();
                                          },
                                          borderRadius: BorderRadius.circular(
                                            21,
                                          ),
                                          child: Container(
                                            height: 42,
                                            width: 42,
                                            decoration: BoxDecoration(
                                              color: isDarkMode
                                                  ? const Color(0xFF18181B)
                                                  : const Color(0xFFF4F4F5),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isDarkMode
                                                    ? const Color(0xFF27272A)
                                                    : const Color(0xFFE4E4E7),
                                              ),
                                            ),
                                            child: Icon(
                                              appBackIcon(
                                                isIOS: isIOSSheet,
                                                isRtl: isAr,
                                              ),
                                              size: 21,
                                              color: isDarkMode
                                                  ? Colors.white70
                                                  : Colors.black87,
                                            ),
                                          ),
                                        ),
                                      ),

                                    // Title
                                    Text(
                                      walletPickTarget == 'from'
                                          ? (context.l10n.fromAccount2)
                                          : (walletPickTarget == 'to'
                                                ? (context.l10n.toAccount2)
                                                : (context.l10n.selectAccount)),
                                      style: TextStyle(
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                        color: isDarkMode
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                    ),

                                    // Balanced spacer
                                    const SizedBox(width: 42),
                                  ],
                                ),
                              ),

                              SizedBox(height: isIOSSheet ? 8 : 14),

                              if (walletPickTarget == 'single' &&
                                  widget.prefillFromVoice?.suggestedAccountId != null)
                                Builder(builder: (context) {
                                  final suggested = availableAccounts.where((a) =>
                                      a.id == widget.prefillFromVoice!.suggestedAccountId.toString()).firstOrNull;
                                  if (suggested == null) return const SizedBox.shrink();
                                  return Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                                    child: Text(
                                      isAr
                                          ? 'اقتراح من عملياتك السابقة: ${suggested.name}. اختره إذا كان صحيحًا.'
                                          : 'Suggested from past transactions: ${suggested.name}. Select it if correct.',
                                      style: TextStyle(fontSize: 12, color: isDarkMode ? Colors.white70 : Colors.black54),
                                    ),
                                  );
                                }),

                              // Direct Wallets List (Clean, No Search, No Recently Used)
                              Expanded(
                                child: _pickerAccounts.isEmpty
                                    ? Center(
                                        child: Text(
                                          context.l10n.noAccountsAvailable,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: isDarkMode
                                                ? Colors.grey[400]
                                                : Colors.grey[600],
                                          ),
                                        ),
                                      )
                                    : isIOSSheet
                                    ? ListView(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        physics: const BouncingScrollPhysics(),
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(14),
                                            child: ColoredBox(
                                              color: iosCardBackground,
                                              child: Column(
                                                children: [
                                                  for (var index = 0;
                                                      index < _pickerAccounts.length;
                                                      index++) ...[
                                                    Builder(builder: (context) {
                                                      final acc = _pickerAccounts[index];
                                                      final isSelected = walletPickTarget == 'from'
                                                          ? acc.id == fromAccountId
                                                          : walletPickTarget == 'to'
                                                              ? acc.id == toAccountId
                                                              : acc.id == selectedAccountId;
                                                      return Material(
                                                        color: Colors.transparent,
                                                        child: InkWell(
                                                          onTap: () {
                                                            HapticFeedback.selectionClick();
                                                            setState(() {
                                                              if (walletPickTarget == 'from') {
                                                                fromAccountId = acc.id;
                                                              } else if (walletPickTarget == 'to') {
                                                                toAccountId = acc.id;
                                                              } else {
                                                                selectedAccountId = acc.id;
                                                              }
                                                            });
                                                            returnToPage0();
                                                          },
                                                          child: Padding(
                                                            padding: const EdgeInsets.symmetric(
                                                              horizontal: 16,
                                                              vertical: 13,
                                                            ),
                                                            child: Row(
                                                              children: [
                                                                Container(
                                                                  width: 38,
                                                                  height: 38,
                                                                  decoration: BoxDecoration(
                                                                    color: iosInsetBackground,
                                                                    shape: BoxShape.circle,
                                                                  ),
                                                                  child: Icon(
                                                                    acc.icon,
                                                                    size: 20,
                                                                    color: isDarkMode
                                                                        ? const Color(0xFFE4E4E7)
                                                                        : const Color(0xFF27272A),
                                                                  ),
                                                                ),
                                                                const SizedBox(width: 14),
                                                                Expanded(
                                                                  child: Column(
                                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                                    children: [
                                                                      Text(
                                                                        acc.name,
                                                                        maxLines: 1,
                                                                        overflow: TextOverflow.ellipsis,
                                                                        style: TextStyle(
                                                                          fontSize: 16,
                                                                          fontWeight: FontWeight.w500,
                                                                          color: isDarkMode
                                                                              ? Colors.white
                                                                              : const Color(0xFF09090B),
                                                                        ),
                                                                      ),
                                                                      const SizedBox(height: 3),
                                                                      Text(
                                                                        acc.currency,
                                                                        style: TextStyle(
                                                                          fontSize: 13,
                                                                          color: isDarkMode
                                                                              ? const Color(0xFF9898A2)
                                                                              : const Color(0xFF8E8E93),
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                if (isSelected)
                                                                  Icon(
                                                                    CupertinoIcons.check_mark,
                                                                    size: 20,
                                                                    color: isDarkMode
                                                                        ? Colors.white
                                                                        : const Color(0xFF09090B),
                                                                  ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }),
                                                    if (index < _pickerAccounts.length - 1)
                                                      Padding(
                                                        padding: const EdgeInsetsDirectional.only(start: 68),
                                                        child: Divider(
                                                          height: 1,
                                                          thickness: 0.5,
                                                          color: iosSeparatorColor,
                                                        ),
                                                      ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : ListView.separated(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        physics: const BouncingScrollPhysics(),
                                        itemCount: _pickerAccounts.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(height: 8),
                                        itemBuilder: (context, index) {
                                          final acc = _pickerAccounts[index];
                                          final isSelected =
                                              walletPickTarget == 'from'
                                              ? acc.id == fromAccountId
                                              : (walletPickTarget == 'to'
                                                    ? acc.id == toAccountId
                                                    : acc.id ==
                                                          selectedAccountId);
                                          return Material(
                                            color: Colors.transparent,
                                            child: InkWell(
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                setState(() {
                                                  if (walletPickTarget ==
                                                      'from') {
                                                    fromAccountId = acc.id;
                                                  } else if (walletPickTarget ==
                                                      'to') {
                                                    toAccountId = acc.id;
                                                  } else {
                                                    selectedAccountId = acc.id;
                                                  }
                                                });
                                                returnToPage0();
                                              },
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                      vertical: 14,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: isSelected
                                                      ? themeColor.withValues(
                                                          alpha: isGlass
                                                              ? 0.18
                                                              : 0.12,
                                                        )
                                                      : (isGlass
                                                            ? (isDarkMode
                                                                  ? Colors.white
                                                                        .withValues(
                                                                          alpha:
                                                                              0.07,
                                                                        )
                                                                  : Colors.white
                                                                        .withValues(
                                                                          alpha:
                                                                              0.52,
                                                                        ))
                                                            : (isDarkMode
                                                                  ? const Color(
                                                                      0xFF18181B,
                                                                    )
                                                                  : const Color(
                                                                      0xFFF4F4F5,
                                                                    ))),
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  border: Border.all(
                                                    color: isSelected
                                                        ? themeColor.withValues(
                                                            alpha: 0.6,
                                                          )
                                                        : (isGlass
                                                              ? (isDarkMode
                                                                    ? Colors
                                                                          .white
                                                                          .withValues(
                                                                            alpha:
                                                                                0.12,
                                                                          )
                                                                    : Colors
                                                                          .white
                                                                          .withValues(
                                                                            alpha:
                                                                                0.85,
                                                                          ))
                                                              : (isDarkMode
                                                                    ? const Color(
                                                                        0xFF27272A,
                                                                      )
                                                                    : const Color(
                                                                        0xFFE4E4E7,
                                                                      ))),
                                                    width: isSelected
                                                        ? 1.5
                                                        : (isGlass ? 0.8 : 1.0),
                                                  ),
                                                  boxShadow: isGlass
                                                      ? [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withValues(
                                                                  alpha:
                                                                      isDarkMode
                                                                      ? 0.12
                                                                      : 0.03,
                                                                ),
                                                            blurRadius: 8,
                                                            offset:
                                                                const Offset(
                                                                  0,
                                                                  2,
                                                                ),
                                                          ),
                                                        ]
                                                      : null,
                                                ),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 40,
                                                      height: 40,
                                                      decoration: BoxDecoration(
                                                        color: isSelected
                                                            ? themeColor
                                                                  .withValues(
                                                                    alpha: 0.2,
                                                                  )
                                                            : (isGlass
                                                                  ? (isDarkMode
                                                                        ? Colors.white.withValues(
                                                                            alpha:
                                                                                0.10,
                                                                          )
                                                                        : Colors.black.withValues(
                                                                            alpha:
                                                                                0.05,
                                                                          ))
                                                                  : (isDarkMode
                                                                        ? const Color(
                                                                            0xFF27272A,
                                                                          )
                                                                        : const Color(
                                                                            0xFFE4E4E7,
                                                                          ))),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              12,
                                                            ),
                                                      ),
                                                      child: Icon(
                                                        acc.icon,
                                                        size: 21,
                                                        color: isSelected
                                                            ? themeColor
                                                            : (isDarkMode
                                                                  ? Colors
                                                                        .white70
                                                                  : Colors
                                                                        .black87),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 14),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            acc.name,
                                                            style: TextStyle(
                                                              fontSize: 15.5,
                                                              fontWeight:
                                                                  isSelected
                                                                  ? FontWeight
                                                                        .w700
                                                                  : FontWeight
                                                                        .w500,
                                                              color: isDarkMode
                                                                  ? Colors.white
                                                                  : Colors
                                                                        .black,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 3,
                                                          ),
                                                          Text(
                                                            '${acc.balance.toStringAsFixed(2)} $currencySymbol',
                                                            style: TextStyle(
                                                              fontSize: 13,
                                                              color: isDarkMode
                                                                  ? Colors
                                                                        .grey[400]
                                                                  : Colors
                                                                        .grey[600],
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    if (isSelected)
                                                      Icon(
                                                        Icons
                                                            .check_circle_rounded,
                                                        size: 22,
                                                        color: themeColor,
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Builder(
              builder: (keyboardContext) {
                final keyboardInset = MediaQuery.viewInsetsOf(
                  keyboardContext,
                ).bottom;
                if (keyboardInset <= 0) {
                  return const SizedBox.shrink();
                }
                return Positioned.directional(
                  textDirection: isAr
                      ? ui.TextDirection.rtl
                      : ui.TextDirection.ltr,
                  end: 16,
                  bottom: keyboardInset + 8,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      amountFocusNode,
                      titleFocusNode,
                      descriptionFocusNode,
                      convertedAmountFocusNode,
                      categorySearchFocusNode,
                    ]),
                    builder: (context, _) {
                      final hasAnyFieldFocus =
                          amountFocusNode.hasFocus ||
                          titleFocusNode.hasFocus ||
                          descriptionFocusNode.hasFocus ||
                          convertedAmountFocusNode.hasFocus ||
                          categorySearchFocusNode.hasFocus;
                      if (!hasAnyFieldFocus) {
                        return const SizedBox.shrink();
                      }
                      return Material(
                        color: isDarkMode ? Colors.white : Colors.black,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            _allowInitialAmountAutoFocus = false;
                            HapticFeedback.selectionClick();
                            FocusScope.of(context).unfocus();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            child: Text(
                              context.l10n.next,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDarkMode ? Colors.black : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssetOperatingDirectionSection({
    required AccountItem asset,
    required AccountItem wallet,
    required bool hasWallet,
    required bool isIncome,
    required bool isDarkMode,
    required bool isGlass,
    required bool isAr,
    required Color themeColor,
    required VoidCallback onPickWallet,
    required VoidCallback onToggleDirection,
  }) {
    final cardColor = isDarkMode ? const Color(0xFF24242A) : Colors.white;
    final cardBorder = isDarkMode
        ? const Color(0xFF37373D)
        : const Color(0xFFE5E5E8);
    final cardShadow = isGlass
        ? [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDarkMode ? 0.12 : 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ]
        : null;

    Widget buildAssetCard() {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cardBorder, width: isGlass ? 0.8 : 1.0),
          boxShadow: cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: themeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(asset.icon, size: 20, color: themeColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                asset.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isDarkMode
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                context.l10n.assetLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildWalletCard() {
      final walletAccent = hasWallet ? themeColor : const Color(0xFFF59E0B);
      return InkWell(
        onTap: onPickWallet,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: hasWallet
                  ? cardBorder
                  : const Color(0xFFF59E0B).withValues(alpha: 0.7),
              width: isGlass ? 0.8 : 1.0,
            ),
            boxShadow: cardShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: walletAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(wallet.icon, size: 20, color: walletAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wallet.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    Text(
                      hasWallet
                          ? context.l10n.selectedWallet
                          : context.l10n.financialWalletRequired,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: hasWallet
                            ? (isDarkMode ? Colors.grey[400] : Colors.grey[600])
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                appForwardIconOf(context),
                size: 22,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[500],
              ),
            ],
          ),
        ),
      );
    }

    final flowsFromAsset = widget.isCapitalMode ? !isIncome : isIncome;
    final walletLabel = hasWallet ? wallet.name : context.l10n.selectedWallet;
    final fromName = flowsFromAsset ? asset.name : walletLabel;
    final toName = flowsFromAsset ? walletLabel : asset.name;

    return Column(
      key: ValueKey('asset_operating_${isIncome ? 'income' : 'expense'}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: themeColor.withValues(alpha: isDarkMode ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    fromName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: themeColor,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: themeColor,
                  ),
                ),
                Flexible(
                  child: Text(
                    toName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: themeColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 7),
          child: Text(
            context.l10n.fromAccount,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ),
        flowsFromAsset ? buildAssetCard() : buildWalletCard(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onToggleDirection,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: cardColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: cardBorder,
                      width: isGlass ? 0.8 : 1.5,
                    ),
                    boxShadow: cardShadow,
                  ),
                  child: Icon(
                    Icons.arrow_downward_rounded,
                    size: 20,
                    color: themeColor,
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 7),
          child: Text(
            context.l10n.toAccount,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ),
        flowsFromAsset ? buildWalletCard() : buildAssetCard(),
        if (widget.isCapitalMode && !isIncome) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cardBorder, width: isGlass ? 0.8 : 1.0),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    context.l10n.recoverableCapital,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${NumberFormat('#,##0.##', 'en_US').format(math.max(0.0, widget.recoverableCapital ?? asset.totalInvestedAmount ?? (asset.hasExplicitPurchasePrice ? (asset.purchasePrice ?? 0.0) : 0.0)))} ${asset.currency}',
                  textDirection: ui.TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCreditCardRepaymentEditSummary(
    WalletTransaction tx, {
    required bool isDarkMode,
    required bool isAr,
  }) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: amountController,
      builder: (context, value, _) {
        final normalized = _cleanNumberString(value.text);
        final currentSourceAmt = double.tryParse(normalized) ?? tx.amount;
        final cardAmt = tx.computeRepaymentCardAmount(currentSourceAmt);
        final cardMatches = (widget.homeState?._customAccounts ?? const [])
            .where((a) => a.id == tx.toAccountId?.toString());
        final cardCurrency = cardMatches.isNotEmpty
            ? cardMatches.first.currency
            : 'EGP';
        final isCross =
            tx.currency.toUpperCase() != cardCurrency.toUpperCase() ||
            (tx.exchangeRate != null && tx.exchangeRate != 1.0);
        final fmt = NumberFormat('#,##0.##', 'en_US');
        final ratePerSource = tx.effectiveCardPerSourceRate;

        return Container(
          key: const Key('cc_repayment_edit_summary'),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDarkMode
                ? Colors.blue.withValues(alpha: 0.14)
                : Colors.blue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.blue.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr
                    ? 'تعديل مبلغ الخصم من ${tx.accountName ?? 'حساب الدفع'} (${tx.currency})'
                    : 'Editing deducted amount from ${tx.accountName ?? 'payment account'} (${tx.currency})',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isAr
                    ? 'سيتم تخفيض دين البطاقة بمقدار: ${fmt.format(cardAmt)} $cardCurrency'
                    : 'Card debt reduction: ${fmt.format(cardAmt)} $cardCurrency',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (isCross) ...[
                const SizedBox(height: 2),
                Text(
                  isAr
                      ? 'سعر الصرف المحفوظ: 1 ${tx.currency} = ${fmt.format(ratePerSource)} $cardCurrency'
                      : 'Stored rate: 1 ${tx.currency} = ${fmt.format(ratePerSource)} $cardCurrency',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDarkMode ? Colors.white70 : Colors.black54,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildAssetCurrencyConversionCard({
    required String assetCurrency,
    required String walletCurrency,
    required bool isIncome,
    required bool isDarkMode,
    required bool isGlass,
    required bool isAr,
    required Color themeColor,
  }) {
    final flowsFromAsset = widget.isCapitalMode ? !isIncome : isIncome;
    final sourceCurrency = flowsFromAsset ? assetCurrency : walletCurrency;
    final targetCurrency = flowsFromAsset ? walletCurrency : assetCurrency;
    const lightBorder = Color(0xFFDCDCE1);
    final fillColor = isDarkMode ? const Color(0xFF24242A) : Colors.white;
    final mutedColor = isDarkMode ? Colors.grey[400] : Colors.grey[600];

    return ListenableBuilder(
      listenable: Listenable.merge([
        amountController,
        convertedAmountController,
        exchangeRateController,
      ]),
      builder: (context, _) {
        final sourceAmount = double.tryParse(
          _cleanNumberString(amountController.text),
        );
        if (sourceAmount == null || sourceAmount <= 0) {
          return const SizedBox.shrink();
        }
        final rate =
            _manualConversionRate ??
            double.tryParse(_cleanNumberString(exchangeRateController.text));
        final marketRate = double.tryParse(
          _cleanNumberString(exchangeRateController.text),
        );
        final hasRate = rate != null && rate > 0;
        final rateText = hasRate ? _formatRateForInput(rate) : null;

        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.fastOutSlowIn,
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, right: 4, bottom: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          flowsFromAsset
                              ? context.l10n.youWillReceiveInCurrency(
                                  targetCurrency,
                                )
                              : context.l10n.equivalentInCurrency(
                                  targetCurrency,
                                ),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: mutedColor,
                          ),
                        ),
                      ),
                      if (_rateManuallyEdited &&
                          marketRate != null &&
                          marketRate > 0)
                        TextButton(
                          onPressed: () {
                            convertedAmountFocusNode.unfocus();
                            setState(() {
                              _manualConversionRate = null;
                              _rateManuallyEdited = false;
                            });
                            _syncConvertedAmountFromRate();
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: isDarkMode
                                ? Colors.white
                                : Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: const Size(0, 34),
                          ),
                          child: Text(
                            context.l10n.useMarketRate,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                AppAdaptiveTextField(
                  key: const ValueKey('asset_converted_amount'),
                  controller: convertedAmountController,
                  focusNode: convertedAmountFocusNode,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    _ThousandsSeparatorInputFormatter(maxDigits: 12),
                  ],
                  textDirection: ui.TextDirection.ltr,
                  textAlign: isAr ? TextAlign.right : TextAlign.left,
                  onChanged: (text) {
                    final entered = double.tryParse(_cleanNumberString(text));
                    setState(() {
                      _manualConversionRate = entered != null && entered > 0
                          ? entered / sourceAmount
                          : null;
                      _rateManuallyEdited = _manualConversionRate != null;
                    });
                  },
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                  decoration: InputDecoration(
                    hintText: _isLoadingRate
                        ? context.l10n.fetchingRate
                        : context.l10n.enterAmountPrompt,
                    hintStyle: TextStyle(
                      fontSize: 15,
                      color: isDarkMode ? Colors.grey[500] : Colors.grey[500],
                    ),
                    filled: true,
                    fillColor: fillColor,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDarkMode
                            ? const Color(0xFF24242A)
                            : lightBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDarkMode
                            ? const Color(0xFF77777F)
                            : const Color(0xFF9A9AA1),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, right: 4, top: 8),
                  child: rateText != null
                      ? Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Directionality(
                              textDirection: ui.TextDirection.ltr,
                              child: Text(
                                '1 $sourceCurrency = $rateText $targetCurrency',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: mutedColor,
                                ),
                              ),
                            ),
                            Text(
                              ' · ${_rateManuallyEdited ? context.l10n.rateCustom : context.l10n.rateMarket}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: mutedColor,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          _isLoadingRate
                              ? context.l10n.fetchingExchangeRate
                              : context.l10n.rateUnavailableEnterAmount,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: !hasRate && _rateUnavailable
                                ? const Color(0xFFF59E0B)
                                : mutedColor,
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KeyboardScrollPadding extends StatelessWidget {
  const _KeyboardScrollPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboardOpen ? 400 : 0),
      child: child,
    );
  }
}

class _ManageAccountsSearchField extends StatefulWidget {
  final bool isDarkMode;
  final bool isGlass;
  final bool isAr;
  final VoidCallback? onTap;
  final ValueChanged<String> onChanged;

  const _ManageAccountsSearchField({
    required this.isDarkMode,
    required this.isGlass,
    required this.isAr,
    this.onTap,
    required this.onChanged,
  });

  @override
  State<_ManageAccountsSearchField> createState() =>
      _ManageAccountsSearchFieldState();
}

class _ManageAccountsSearchFieldState
    extends State<_ManageAccountsSearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.isNotEmpty;
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: widget.isGlass
            ? (widget.isDarkMode
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05))
            : (widget.isDarkMode
                  ? const Color(0xFF222226)
                  : const Color(0xFFF3F4F6)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: _controller,
        onTap: widget.onTap,
        onChanged: (val) {
          setState(() {});
          widget.onChanged(val);
        },
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: widget.isDarkMode ? Colors.white : Colors.black,
        ),
        decoration: InputDecoration(
          hintText: widget.isAr
              ? 'ابحث بالاسم أو نوع الحساب...'
              : 'Search by name or currency...',
          hintStyle: TextStyle(
            fontSize: 13,
            color: widget.isDarkMode ? Colors.white38 : Colors.black38,
          ),
          prefixIcon: Icon(
            CupertinoIcons.search,
            size: 17,
            color: widget.isDarkMode ? Colors.white38 : Colors.black38,
          ),
          suffixIcon: hasText
              ? GestureDetector(
                  onTap: () {
                    _controller.clear();
                    setState(() {});
                    widget.onChanged('');
                  },
                  child: Icon(
                    CupertinoIcons.clear_circled_solid,
                    size: 17,
                    color: widget.isDarkMode ? Colors.white38 : Colors.black38,
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}

Future<bool?> _showCreditNumberEditorDialog({
  required BuildContext hostContext,
  required String title,
  required String hint,
  required TextEditingController controller,
  required bool formatThousands,
  required bool allowDecimals,
  required bool isDarkMode,
  required bool isAr,
  String? prefixText,
  String? suffixText,
}) {
  final bg = isDarkMode ? const Color(0xFF18181B) : Colors.white;
  final fg = isDarkMode ? Colors.white : const Color(0xFF09090B);
  final muted = isDarkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
  final fieldBg = isDarkMode
      ? const Color(0xFF27272A)
      : const Color(0xFFF4F4F5);
  return showDialog<bool>(
    context: hostContext,
    builder: (dlgCtx) => Directionality(
      textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: AlertDialog(
        backgroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 17),
        ),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(
              decimal: allowDecimals,
            ),
            inputFormatters: [
              if (formatThousands)
                ThousandsSeparatorInputFormatter(maxDigits: 12)
              else if (!allowDecimals)
                FilteringTextInputFormatter.digitsOnly,
            ],
            style: TextStyle(
              color: fg,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: hint,
              hintStyle: TextStyle(color: muted),
              prefixText: prefixText != null ? '$prefixText ' : null,
              prefixStyle: TextStyle(
                color: muted,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              suffixText: suffixText,
              suffixStyle: TextStyle(
                color: muted,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: Text(
              dlgCtx.l10n.cancel,
              style: TextStyle(color: muted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: Text(
              dlgCtx.l10n.save,
              style: TextStyle(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ConvertToCreditCardSheet extends StatefulWidget {
  final AccountItem account;
  final List<AccountItem> availablePaidFromAccounts;
  final Widget accountLogo;
  final bool isDarkMode;
  final bool isAr;
  final bool isGlass;
  final Future<void> Function(AccountItem converted) onConfirm;

  const _ConvertToCreditCardSheet({
    required this.account,
    required this.availablePaidFromAccounts,
    required this.accountLogo,
    required this.isDarkMode,
    required this.isAr,
    required this.isGlass,
    required this.onConfirm,
  });

  @override
  State<_ConvertToCreditCardSheet> createState() =>
      _ConvertToCreditCardSheetState();
}

class _ConvertToCreditCardSheetState extends State<_ConvertToCreditCardSheet> {
  final _limitCtrl = TextEditingController();
  final _dueDayCtrl = TextEditingController();
  final _billDayCtrl = TextEditingController();
  final _availableCtrl = TextEditingController();
  final _limitFocusNode = FocusNode();

  AccountItem? _paidFromAccount;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.account.defaultPaymentAccountId != null) {
      _paidFromAccount = widget.availablePaidFromAccounts
          .where((a) => int.tryParse(a.id) == widget.account.defaultPaymentAccountId)
          .firstOrNull;
    }
    _limitCtrl.addListener(_onChanged);
    _dueDayCtrl.addListener(_onChanged);
    _billDayCtrl.addListener(_onChanged);
    _availableCtrl.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _limitFocusNode.requestFocus();
    });
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _limitCtrl.dispose();
    _dueDayCtrl.dispose();
    _billDayCtrl.dispose();
    _availableCtrl.dispose();
    _limitFocusNode.dispose();
    super.dispose();
  }

  double? get _parsedLimit {
    final v = double.tryParse(_limitCtrl.text.trim().replaceAll(',', ''));
    return (v != null && v > 0) ? v : null;
  }

  double? get _parsedAvailable {
    final text = _availableCtrl.text.trim().replaceAll(',', '');
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  int? get _parsedDueDay {
    final text = _dueDayCtrl.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  int? get _parsedBillDay {
    final text = _billDayCtrl.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  bool get _isValid {
    final limit = _parsedLimit;
    if (limit == null || limit <= 0) return false;
    final avail = _parsedAvailable;
    if (avail == null || avail < 0 || avail > limit) return false;
    final due = _parsedDueDay;
    if (due != null && (due < 1 || due > 31)) return false;
    final bill = _parsedBillDay;
    if (bill != null && (bill < 1 || bill > 31)) return false;
    return true;
  }

  Future<void> _pickPaidFrom() async {
    FocusScope.of(context).unfocus();
    final res = await CreditCardDetailsModal.showAccountPickerSheet(
      hostContext: context,
      wallets: widget.availablePaidFromAccounts,
      selectedAccountId: _paidFromAccount != null
          ? int.tryParse(_paidFromAccount!.id)
          : null,
      isAr: widget.isAr,
      title: context.l10n.paidFromLabel,
      subtitle: widget.isAr
          ? 'اختر الحساب الذي تسدد منه هذه البطاقة عادةً'
          : 'The account you usually pay this card from',
      includeNoneOption: true,
    );
    if (res == null || !res.picked || !mounted) return;
    setState(() => _paidFromAccount = res.account);
  }

  Future<void> _submit() async {
    final limit = _parsedLimit;
    final avail = _parsedAvailable;
    if (limit == null || avail == null || !_isValid || _isSubmitting) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSubmitting = true);
    final newDebt = (limit - avail).clamp(0.0, limit);
    final paidFromId = _paidFromAccount != null
        ? int.tryParse(_paidFromAccount!.id)
        : null;
    final converted = widget.account.copyWith(
      type: 'credit_card',
      clearProvider: true,
      clearBankName: true,
      clearAccountNumber: true,
      clearCardNumbers: true,
      clearNotificationMethod: true,
      creditLimit: limit,
      dueDay: _parsedDueDay,
      billingDay: _parsedBillDay,
      balance: newDebt,
      creditBalanceConfirmed: true,
      defaultPaymentAccountId: paidFromId,
      clearDefaultPaymentAccountId: paidFromId == null,
      receiveAtmWithdrawals: false,
      autoAddInstapayFee: false,
    );
    try {
      await widget.onConfirm(converted);
      if (mounted) {
        Navigator.pop(context, converted);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      MessageService.showError(
        context: context,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final isDark = widget.isDarkMode;
    final useIOSGlassButton = Platform.isIOS;
    final fg = isDark ? Colors.white : const Color(0xFF09090B);
    final muted = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F7F8);
    final surface = isDark ? const Color(0xFF1F1F23) : Colors.white;
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE4E4E7);
    final divider = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE4E4E7);
    final limit = _parsedLimit;
    final avail = _parsedAvailable;
    final limitEntered = limit != null && limit > 0;
    final exceedsLimit = limit != null && avail != null && avail > limit;
    final computedOwed =
        (limit != null && avail != null && avail >= 0 && avail <= limit)
        ? (limit - avail).clamp(0.0, limit)
        : null;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final viewPadBottom = MediaQuery.viewPaddingOf(context).bottom;
    final bottomArea = keyboardInset > 0 ? keyboardInset : viewPadBottom;

    Widget buildBackButton() {
      if (useIOSGlassButton) {
        return GlassButton(
          width: 40,
          height: 40,
          shape: const LiquidOval(),
          useOwnLayer: true,
          quality: GlassQuality.premium,
          settings: isDark
              ? LiquidGlassSettings.ios27Dark.copyWith(
                  glassColor: const Color(0x28FFFFFF),
                  frostOpacity: 0.70,
                )
              : LiquidGlassSettings.ios27Light.copyWith(
                  glassColor: const Color(0xB8FFFFFF),
                  frostOpacity: 0.70,
                ),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.pop(context, null);
          },
          icon: Icon(appBackIconOf(context), size: 18, color: fg),
        );
      }
      return Material(
        color: surface,
        shape: CircleBorder(side: BorderSide(color: cardBorder)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => Navigator.pop(context, null),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(appBackIconOf(context), color: fg, size: 18),
          ),
        ),
      );
    }

    Widget dayPillCard({
      required String label,
      required TextEditingController controller,
      required String hint,
    }) => Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                context.l10n.dayLabel,
                style: TextStyle(
                  color: fg,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: controller,
                  cursorColor: fg,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  style: TextStyle(
                    color: fg,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: hint,
                    hintStyle: TextStyle(
                      color: muted.withValues(alpha: 0.45),
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Container(
        color: sheetBg,
        child: Directionality(
          textDirection: isAr ? ui.TextDirection.rtl : ui.TextDirection.ltr,
          child: Stack(
          children: [
            Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    children: [
                      buildBackButton(),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'تحويل إلى بطاقة ائتمان'
                              : 'Convert to credit card',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: fg,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(
                      20,
                      6,
                      20,
                      96 + bottomArea,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      // Account Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: cardBorder, width: 1),
                        ),
                        child: Row(
                          children: [
                            widget.accountLogo,
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.account.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isAr
                                        ? 'المعاملات السابقة تبقى كما هي'
                                        : 'Transactions remain unchanged',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${MoneyFormatter.format(widget.account.balance.abs())} ${widget.account.currency}',
                              textDirection: ui.TextDirection.ltr,
                              style: TextStyle(
                                color: fg,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Big Centered Inputs Card
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: cardBorder, width: 1),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.creditLimitUpper,
                              style: TextStyle(
                                color: muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                IntrinsicWidth(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 72,
                                      maxWidth: 210,
                                    ),
                                    child: TextField(
                                      controller: _limitCtrl,
                                      focusNode: _limitFocusNode,
                                      autofocus: true,
                                      cursorColor: fg,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      inputFormatters: [
                                        ThousandsSeparatorInputFormatter(
                                          maxDigits: 12,
                                        ),
                                      ],
                                      style: TextStyle(
                                        color: fg,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                      ),
                                      decoration: InputDecoration(
                                        filled: false,
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        hintText: '0.00',
                                        hintStyle: TextStyle(
                                          color: muted.withValues(alpha: 0.35),
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  widget.account.currency,
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Divider(
                                height: 1,
                                thickness: 0.8,
                                color: divider,
                              ),
                            ),
                            Text(
                              isAr
                                  ? 'المتاح حالياً'
                                  : 'AVAILABLE CREDIT RIGHT NOW',
                              style: TextStyle(
                                color: muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                IntrinsicWidth(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 72,
                                      maxWidth: 185,
                                    ),
                                    child: TextField(
                                      controller: _availableCtrl,
                                      enabled: limitEntered,
                                      cursorColor: exceedsLimit
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF10B981),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      inputFormatters: [
                                        ThousandsSeparatorInputFormatter(
                                          maxDigits: 12,
                                        ),
                                      ],
                                      style: TextStyle(
                                        color: exceedsLimit
                                            ? const Color(0xFFEF4444)
                                            : const Color(0xFF10B981),
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                      ),
                                      decoration: InputDecoration(
                                        filled: false,
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        disabledBorder: InputBorder.none,
                                        hintText: '0.00',
                                        hintStyle: TextStyle(
                                          color: const Color(0xFF10B981)
                                              .withValues(
                                                alpha: limitEntered ? 0.35 : 0.2,
                                              ),
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  widget.account.currency,
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                if (computedOwed != null)
                                  Text(
                                    '${context.l10n.owedLabel}: ${MoneyFormatter.format(computedOwed)}',
                                    style: TextStyle(
                                      color: isDark
                                          ? const Color(0xFFFBBF24)
                                          : const Color(0xFFD97706),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            ),
                            if (exceedsLimit) ...[
                              const SizedBox(height: 8),
                              Text(
                                isAr
                                    ? 'الرصيد المتاح لا يمكن أن يتجاوز الحد الائتماني'
                                    : 'Available credit cannot exceed your credit limit',
                                style: const TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // 2-Column Day Pills
                      Row(
                        children: [
                          Expanded(
                            child: dayPillCard(
                              label: context.l10n.paymentDueUpper,
                              controller: _dueDayCtrl,
                              hint: '28',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: dayPillCard(
                              label: context.l10n.billDayUpper,
                              controller: _billDayCtrl,
                              hint: '10',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Paid from Pill
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _pickPaidFrom,
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: cardBorder, width: 1),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.l10n.paidFromUpper,
                                        style: TextStyle(
                                          color: muted,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          if (_paidFromAccount != null) ...[
                                            Icon(
                                              _paidFromAccount!.icon,
                                              size: 17,
                                              color: fg,
                                            ),
                                            const SizedBox(width: 7),
                                          ],
                                          Expanded(
                                            child: Text(
                                              _paidFromAccount?.name ??
                                                  (isAr
                                                      ? 'بدون حساب'
                                                      : 'No account'),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: _paidFromAccount != null
                                                    ? fg
                                                    : muted,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  appForwardIconOf(context),
                                  size: 16,
                                  color: muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
            // Floating Pill CTA above keyboard / safe area
            Positioned(
              left: 20,
              right: 20,
              bottom: keyboardInset > 0 ? keyboardInset + 22 : viewPadBottom + 28,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.35 : 0.14,
                      ),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: (_isValid && !_isSubmitting) ? _submit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fg,
                    disabledBackgroundColor: _isSubmitting
                        ? fg
                        : (isDark
                              ? const Color(0xFF27272A)
                              : const Color(0xFFD4D4D8)),
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    disabledForegroundColor: _isSubmitting
                        ? (isDark ? Colors.black : Colors.white)
                        : const Color(0xFF71717A),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: _isSubmitting
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: isDark ? Colors.black : Colors.white,
                          ),
                        )
                      : Text(
                          isAr
                              ? 'تحويل إلى بطاقة ائتمان'
                              : 'Convert to Credit Card',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
