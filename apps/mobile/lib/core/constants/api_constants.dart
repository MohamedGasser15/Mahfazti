class ApiEndpoints {
  // Auth
  static const String login = 'api/auth/login';
  static const String register = 'api/auth/register';
  static const String sendCode = 'api/auth/registration-codes';
  static const String verifyEmail = 'api/auth/registration-codes/verify';
  static const String forgotPassword = 'api/auth/password-reset-codes';
  static const String verifyResetCode = 'api/auth/password-reset-codes/verify';
  static const String resetPassword = 'api/auth/password-reset';
  static const String refresh = 'api/auth/token/refresh';
  static const String revoke = 'api/auth/revoke';
  static const String logout = 'api/auth/logout';
  static const String checkEmail = 'api/Auth/check-email';
  static const String googleLogin = 'api/Auth/GoogleMobile';
  static const String facebookLogin = 'api/Auth/FacebookMobile';

  // Accounts & Wealth
  static const String accounts = 'api/accounts';
  static const String accountById = 'api/accounts/';
  static const String wealthSummary = 'api/accounts/wealth-summary';
  static String wealthHistory(String range) =>
      'api/accounts/wealth-history?range=${Uri.encodeComponent(range)}';
  static String exchangeRate(String from, String to) =>
      'api/accounts/exchange-rate?from=${Uri.encodeComponent(from)}&to=${Uri.encodeComponent(to)}';
  static const String metalQuotes = 'api/accounts/metals/quotes';
  static String metalDetails(String id) => 'api/accounts/$id/metals';
  static String metalHistory(String id, String range) =>
      'api/accounts/$id/metals/history?range=$range';
  static String metalHistoricalPrice(
    String type,
    String karat,
    String currency,
    DateTime date,
  ) =>
      'api/accounts/metals/historical-price?metalType=$type&karat=$karat&currency=$currency&date=${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  static String metalTransactions(String id) =>
      'api/accounts/$id/metals/transactions';
  static String metalTransactionDelete(String id, int txId) =>
      'api/accounts/$id/metals/transactions/$txId';
  static String metalSettings(String id) => 'api/accounts/$id/metals/settings';

  // Assets
  static String assetDetails(String id) => 'api/accounts/$id/assets';
  static String assetTransactions(String id) =>
      'api/accounts/$id/assets/transactions';
  static String assetTransactionDelete(String id, int txId) =>
      'api/accounts/$id/assets/transactions/$txId';
  static String assetDeleteWithOption(String id) =>
      'api/accounts/$id/assets/delete-with-option';

  // Credit Cards
  static String creditCardDetails(String id) => 'api/credit-cards/$id/details';
  static String creditCardStatements(String id) =>
      'api/credit-cards/$id/statements';
  static String creditCardInstallments(String id) =>
      'api/credit-cards/$id/installments';
  static String creditCardInstallmentById(String id, int planId) =>
      'api/credit-cards/$id/installments/$planId';
  static String creditCardPay(String id) => 'api/credit-cards/$id/pay';
  static String creditCardAdjustAvailable(String id) =>
      'api/credit-cards/$id/adjust-available-credit';
  static String creditCardSplitBalance(String id) =>
      'api/credit-cards/$id/split-balance';
  static String creditCardDefaultPaymentAccount(String id) =>
      'api/credit-cards/$id/default-payment-account';
  static const String creditCardUpcoming = 'api/credit-cards/upcoming';

  // Bank Certificates & Deposits
  static const String certificatePreview = 'api/certificates/preview';
  static const String certificates = 'api/certificates';
  static String certificateDetails(String id) => 'api/certificates/$id/details';
  static String certificateById(String id) => 'api/certificates/$id';
  static String certificatePayouts(String id) => 'api/certificates/$id/payouts';
  static String certificatePayoutById(String id, int payoutId) =>
      'api/certificates/$id/payouts/$payoutId';
  static String certificateSubscription(String id) =>
      'api/certificates/$id/subscription';
  static String certificateAcknowledgeMaturity(String id) =>
      'api/certificates/$id/acknowledge-maturity';
  static String certificateTransferToGoal(String id) =>
      'api/certificates/$id/transfer-to-goal';
  static String certificateGoalLinks(String id) =>
      'api/certificates/$id/goal-links';
  static String certificateGoalLinkById(String id, int goalAccountId) =>
      'api/certificates/$id/goal-links/$goalAccountId';

  // Savings Goals
  static const String savingsGoals = 'api/savings-goals';
  static String savingsGoalById(int id) => 'api/savings-goals/$id';
  static String savingsGoalContributions(int id) =>
      'api/savings-goals/$id/contributions';
  static String savingsGoalTransactions(int id) =>
      'api/savings-goals/$id/transactions';
  static String savingsGoalTopUp(int id) => 'api/savings-goals/$id/top-up';
  static String savingsGoalWithdraw(int id) => 'api/savings-goals/$id/withdraw';
  static String savingsGoalSpend(int id) => 'api/savings-goals/$id/spend';
  static String savingsGoalReverseTransaction(int id, int txId) =>
      'api/savings-goals/$id/transactions/$txId';
  static String savingsGoalLinkCertificate(int id, int certId) =>
      'api/savings-goals/$id/link-certificate/$certId';
  static String savingsGoalLinkGold(int id, int goldId) =>
      'api/savings-goals/$id/link-gold/$goldId';
  static const String certificateUpcoming = 'api/certificates/upcoming';

  // Wallet & Transactions
  static const String walletHome = 'api/wallet/home';
  static const String walletBalance = 'api/wallet/balance';
  static const String walletTransactions = 'api/wallet/transactions';
  static const String walletAddTransaction = 'api/wallet/transactions/add';
  static const String walletUpdateTransaction =
      'api/wallet/transactions/update';
  static String walletAdjustmentMetadata(int id) =>
      'api/wallet/transactions/$id/adjustment-metadata';
  static const String walletDeleteTransaction =
      'api/wallet/transactions/delete';
  static const String walletTransfer = 'api/wallet/transfer';
  static const String walletSummary = 'api/wallet/summary';
  static const String walletVoiceParse = 'api/wallet/voice-parse';
  static const String budget = 'api/budget';
  static const String budgetCategory = 'api/Budget/category';
  static const String budgetCategoryMutation = 'api/Budget/category-mutation';
  static const String budgetGroup = 'api/Budget/group';
  static const String budgetBillingCycle = 'api/Budget/billing-cycle';
  static const String budgetBillingCyclePreview =
      'api/Budget/billing-cycle/preview';

  // Categories & Groups
  static const String categories = 'api/Category';
  static const String categoryById = 'api/Category/';
  static const String categoryGroups = 'api/category-groups';
  static const String categoryGroupMappings = 'api/category-groups/mappings';
  static const String categoryGroupAssign = 'api/category-groups/assign';

  // Personal Recurring Bills & Subscriptions
  static const String recurringBills = 'api/recurring-bills';
  static const String recurringIncomes = 'api/recurring-incomes';

  // AI Financial Advisor & Voice
  static const String aiChat = 'api/ai/chat';
  static const String aiConversations = 'api/ai/conversations';
  static const String aiVoiceParse = 'api/ai/voice-parse';

  // Banks & Financial Institutions
  static const String banks = 'api/banks';

  // Pricing Plans (SaaS) & In-App Purchases
  static const String plans = 'api/Plans';
  static const String verifyIapSubscription = 'api/Subscriptions/verify-iap';
  static const String mySubscription = 'api/Subscriptions/current';
  static const String cancelSubscription = 'api/Subscriptions/cancel';

  // Profile & Preferences
  static const String profileGet = 'api/Profile/get';
  static const String closeAccount = 'api/profile/close';
  static const String closeAccountRequirements =
      'api/profile/close-requirements';
  static const String profileUpdate = 'api/Profile/update';
  static const String changePassword = 'api/Profile/change-password';
  static const String registerFcmToken = 'api/Profile/fcm-token';
  static const String setCurrency = 'api/profile/currency';
  static const String setLanguage = 'api/profile/language';

  // Investment Portfolios (Stocks & Crypto)
  static const String portfolios = 'api/portfolios';
  static const String portfolioMarketSearch = 'api/portfolios/market/search';
  static const String portfolioMarketQuote = 'api/portfolios/market/quote';
  static const String portfolioMigrateLegacy = 'api/portfolios/migrate-legacy';
  static String portfolioDetails(int id, {bool refreshQuotes = false}) =>
      'api/portfolios/$id?refreshQuotes=$refreshQuotes';
  static String portfolioTopUp(int id) => 'api/portfolios/$id/top-up';
  static String portfolioWithdraw(int id) => 'api/portfolios/$id/withdraw';
  static String portfolioBuy(int id) => 'api/portfolios/$id/buy';
  static String portfolioSell(int id) => 'api/portfolios/$id/sell';
  static String portfolioTransaction(int id, int txId) =>
      'api/portfolios/$id/transactions/$txId';
  static String portfolioPositionValuation(int id, int posId) =>
      'api/portfolios/$id/positions/$posId/valuation';
  static String portfolioConfirmQuantity(int id, int posId) =>
      'api/portfolios/$id/positions/$posId/confirm-quantity';
  static String portfolioLifecycle(int id) => 'api/portfolios/$id/lifecycle';
  static String portfolioPositionHistory(int id, int posId, {int days = 30}) =>
      'api/portfolios/$id/positions/$posId/history?days=$days';
}
