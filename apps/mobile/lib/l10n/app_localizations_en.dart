// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get aboutUs => 'About Us';

  @override
  String get account => 'Account';

  @override
  String get accountCreatedSuccess => 'Account created successfully!';

  @override
  String get verify => 'Verify';

  @override
  String get sendCode => 'Send Code';

  @override
  String get add => 'Add';

  @override
  String get addDeposit => 'Add Deposit';

  @override
  String get addTransaction => 'Add Transaction';

  @override
  String get addWithdrawal => 'Add Withdrawal';

  @override
  String get addYourFirstTransaction => 'Add your first transaction';

  @override
  String get advancedSettings => 'Advanced Settings';

  @override
  String get all => 'All';

  @override
  String get allTransactionsInOnePlace => 'All your transactions in one place';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get amount => 'Amount';

  @override
  String get amountGreaterThanZero => 'Amount must be greater than 0';

  @override
  String get analytics => 'Wealth';

  @override
  String get couldNotLoadAnalytics => 'Couldn\'t load analytics';

  @override
  String get previousPeriod => 'Previous period';

  @override
  String get savingsRate => 'Savings Rate';

  @override
  String get vsPreviousPeriod => 'vs previous period';

  @override
  String get any => 'Any';

  @override
  String get app => 'App';

  @override
  String get appIcon => 'App Icon';

  @override
  String get appLanguage => 'App Language';

  @override
  String get appTitle => 'Mahfazti';

  @override
  String get apply => 'Apply';

  @override
  String get arabic => 'Arabic';

  @override
  String get authenticationSettings => 'Authentication Settings';

  @override
  String get bar => 'Bar';

  @override
  String get biggestSpend => 'Biggest spend';

  @override
  String get biometricAuthenticationFailed => 'Authentication failed';

  @override
  String get biometricAuthenticationSubtitle =>
      'Use Face ID / Fingerprint to log in';

  @override
  String get biometricDisabledSuccess => 'Biometric authentication disabled';

  @override
  String get biometricEnableFailed =>
      'Could not enable biometric authentication';

  @override
  String get biometricEnabledSuccess => 'Biometric authentication enabled';

  @override
  String biometricLoginDescription(Object biometricName) {
    return 'You can use $biometricName for faster and more secure login.';
  }

  @override
  String get budget => 'Budget';

  @override
  String get budgetOverview => 'Budget Overview';

  @override
  String get budgetTip => 'Budget Tip';

  @override
  String budgetUpdated(Object amount) {
    return 'Budget updated to $amount';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get cancelAnytime => 'You can cancel anytime';

  @override
  String get cannotOpenStore => 'Cannot open store';

  @override
  String get cannotOpenUrl => 'Cannot open URL';

  @override
  String get categories => 'Categories';

  @override
  String get category => 'Category';

  @override
  String get categoryBills => 'Bills';

  @override
  String get categoryEducation => 'Education';

  @override
  String get categoryEntertainment => 'Entertainment';

  @override
  String get categoryFood => 'Food';

  @override
  String get categoryFoodDining => 'Food & Dining';

  @override
  String get categoryFreelance => 'Freelance';

  @override
  String get categoryHealth => 'Health';

  @override
  String get categoryOther => 'Other';

  @override
  String get categorySalary => 'Salary';

  @override
  String get categoryShopping => 'Shopping';

  @override
  String get categoryTransportation => 'Transportation';

  @override
  String get categoryUtilities => 'Utilities';

  @override
  String get changeAppIcon => 'Change App Icon';

  @override
  String get changeAppLanguage => 'Change app language';

  @override
  String get changePasscode => 'Change Passcode';

  @override
  String get chartVisualization => 'Chart Visualization';

  @override
  String get chooseNewPasscodeDescription => 'Choose a new 6-digit passcode';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get close => 'Close';

  @override
  String get closeAccount => 'Close Account';

  @override
  String get confirmCloseAccountTitle => 'Delete your account?';

  @override
  String get closeAccountConfirmation =>
      'Your account data will be deleted permanently. Cancel any renewing subscription separately in the app store.';

  @override
  String get closeAccountPasswordHint => 'Current password (if any)';

  @override
  String get closeAccountContinue => 'Continue';

  @override
  String get closeAccountFinalTitle => 'Delete your account?';

  @override
  String get closeAccountFinalMessage =>
      'This is the final step. Your financial data will be deleted permanently and cannot be restored.';

  @override
  String get closeAccountFinalAction => 'Delete my account';

  @override
  String get closeAccountDeleting => 'Closing account...';

  @override
  String get closeAccountFailed => 'Could not close account. Please try again.';

  @override
  String get codeResent => 'Code resent';

  @override
  String codeResentTo(Object email) {
    return 'Code resent to $email';
  }

  @override
  String get codeVerifiedSuccess => 'Verified successfully! Redirecting...';

  @override
  String get complete => 'Complete';

  @override
  String get completeRegistration => 'Complete Registration';

  @override
  String confirmDeleteTransaction(Object title) {
    return 'Are you sure you want to delete \"$title\"?';
  }

  @override
  String get confirmNewPasscode => 'Confirm new passcode';

  @override
  String get confirmNewPasscodeDescription =>
      'Re-enter your new passcode to confirm';

  @override
  String get confirmPasscode => 'Confirm passcode';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get considerSaving => 'Consider saving 20% of your income.';

  @override
  String get continueText => 'Continue';

  @override
  String get controlDescription =>
      'Get accurate reports of your expenses and save smartly';

  @override
  String get controlYourExpenses => 'Control Your Expenses';

  @override
  String get currency => 'Currency';

  @override
  String get currencyAED => 'UAE Dirham';

  @override
  String get currencyEGP => 'Egyptian Pound';

  @override
  String get currencyEUR => 'Euro';

  @override
  String get currencyKWD => 'Kuwaiti Dinar';

  @override
  String get currencySAR => 'Saudi Riyal';

  @override
  String get currencySavedSuccess => 'Currency saved successfully';

  @override
  String get currencyUSD => 'US Dollar';

  @override
  String get currentIcon => 'Current Icon';

  @override
  String get currentPlan => 'Current Plan';

  @override
  String get currentPasscode => 'Current passcode';

  @override
  String get customizeYourAppExperience => 'Customize your app experience';

  @override
  String get dailyAverage => 'Daily Avg';

  @override
  String get dark => 'Dark';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get date => 'Date';

  @override
  String get daysAgo => 'd ago';

  @override
  String get delete => 'Delete';

  @override
  String get deleteTransaction => 'Delete Transaction';

  @override
  String get depositAddedSuccess => 'Deposit added successfully!';

  @override
  String get description => 'Description';

  @override
  String get descriptionOptional => 'Description (Optional)';

  @override
  String get displayMode => 'Display Mode';

  @override
  String get done => 'Done';

  @override
  String get dontHaveAccount => 'Don\'t have an account?';

  @override
  String get edit => 'Edit';

  @override
  String get editDeposit => 'Edit Deposit';

  @override
  String get editWithdrawal => 'Edit Withdrawal';

  @override
  String get email => 'Email';

  @override
  String get emailAlreadyInUse => 'Email already in use';

  @override
  String get emailPlaceholder => 'email';

  @override
  String enableBiometric(Object biometricName) {
    return 'Enable $biometricName';
  }

  @override
  String get endDate => 'End date';

  @override
  String get english => 'English';

  @override
  String get enterAmount => 'Please enter an amount';

  @override
  String get enterCodeSentToEmail =>
      'Enter the 6-digit code sent to your email';

  @override
  String get enterCodeSentToEmailForLogin =>
      'Enter the 6-digit code sent to your email';

  @override
  String get enterCurrentAndSetNewPasscode =>
      'Enter your current passcode and set a new one';

  @override
  String get enterCurrentPasscode => 'Enter current passcode';

  @override
  String get enterFullName => 'Enter full name';

  @override
  String get enterNewEmail => 'Enter new email';

  @override
  String get enterNewEmailDescription =>
      'We\'ll send a verification code to your new email address.';

  @override
  String get enterNewPasscode => 'Enter new passcode';

  @override
  String get enterPhoneNumber => 'Enter phone number';

  @override
  String get enterPin => 'Enter PIN';

  @override
  String get enterPinDescription =>
      'Enter your 6-digit PIN to access your wallet';

  @override
  String get enterTitle => 'Please enter a title';

  @override
  String get enterUserName => 'Enter username';

  @override
  String get enterValidAmount => 'Please enter a valid amount';

  @override
  String get enterValidNumber => 'Please enter a valid number';

  @override
  String get enterVerificationCode => 'Enter verification code';

  @override
  String get enterVerificationCodeSentToEmail =>
      'Enter the verification code we sent to your email';

  @override
  String get enterYourDetails => 'Enter your details to complete your account';

  @override
  String get enterYourEmailDescription =>
      'Enter your email to create an account or log in again';

  @override
  String get enterYourPasscode => 'Enter your passcode';

  @override
  String get error => 'Error';

  @override
  String errorDeletingTransaction(Object error) {
    return 'Error: $error';
  }

  @override
  String errorLoadingData(Object error) {
    return 'Failed to load data: $error';
  }

  @override
  String errorWithDetails(Object error) {
    return 'Error: $error';
  }

  @override
  String get expense => 'Expense';

  @override
  String get expensesByCategory => 'Expenses by Category';

  @override
  String get failed => 'failed';

  @override
  String failedToAddTransaction(Object error) {
    return 'Failed to add transaction: $error';
  }

  @override
  String get failedToDeleteTransaction => 'Failed to delete transaction';

  @override
  String failedToDeleteWithError(Object error) {
    return 'Failed to delete: $error';
  }

  @override
  String failedToLoadAnalytics(Object error) {
    return 'Failed to load analytics: $error';
  }

  @override
  String failedToLoadCategories(Object error) {
    return 'Failed to load categories: $error';
  }

  @override
  String failedToLoadInsights(Object error) {
    return 'Failed to load insights: $error';
  }

  @override
  String failedToLoadMore(Object error) {
    return 'Failed to load more: $error';
  }

  @override
  String failedToLoadProfile(Object error) {
    return 'Failed to load profile: $error';
  }

  @override
  String failedToLoadTransactions(Object error) {
    return 'Failed to load transactions: $error';
  }

  @override
  String get failedToResend => 'Failed to resend';

  @override
  String get failedToResetPasscode => 'Failed to reset passcode';

  @override
  String get failedToSaveCurrency => 'Failed to save currency';

  @override
  String get failedToSendCode => 'Failed to send code';

  @override
  String get failedToUpdateProfile => 'Failed to update profile';

  @override
  String failedToUpdateTransaction(Object error) {
    return 'Failed to update transaction: $error';
  }

  @override
  String failedWithDetails(Object error) {
    return 'Failed: $error';
  }

  @override
  String get featureComingSoon => 'Feature coming soon!';

  @override
  String get filter => 'Filter';

  @override
  String get filterTransactions => 'Filter Transactions';

  @override
  String get followUsOnInstagram => 'Follow us on Instagram';

  @override
  String get followUsOnTwitter => 'Follow us on Twitter';

  @override
  String get forgot => 'Forgot?';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get forgotPin => 'Forgot PIN?';

  @override
  String get forgotPinDescription =>
      'We\'ll send a new verification code to your email to reset your PIN.';

  @override
  String get free => 'Free';

  @override
  String get from => 'From';

  @override
  String get fullName => 'Full Name';

  @override
  String get getStarted => 'Get Started';

  @override
  String get groceryShopping => 'Grocery Shopping';

  @override
  String get helpSupport => 'Help & Support';

  @override
  String get hideBalances => 'Hide Balances';

  @override
  String get hideYourBalancesForPrivacy => 'Hide your balances for privacy';

  @override
  String get home => 'Home';

  @override
  String get hoursAgo => 'h ago';

  @override
  String get income => 'Income';

  @override
  String get incomeByCategory => 'Income by Category';

  @override
  String get incorrectPin => 'Incorrect PIN';

  @override
  String get invalidCode => 'Invalid code';

  @override
  String get invalidCodePasted => 'Invalid pasted code, please enter 6 digits';

  @override
  String get invalidPasscode => 'Invalid passcode';

  @override
  String get invalidVerificationCode => 'Invalid verification code';

  @override
  String get keepDescription =>
      'Follow your daily savings and watch them grow over time';

  @override
  String get keepYourSavings => 'Keep Your Savings';

  @override
  String get language => 'Language';

  @override
  String get lastMonthExpenses => 'Last month expenses';

  @override
  String get last7Days => 'Last 7 days';

  @override
  String get last30Days => 'Last 30 days';

  @override
  String get last90Days => 'Last 90 days';

  @override
  String get customRange => 'Custom range';

  @override
  String get left => 'Left';

  @override
  String get light => 'Light';

  @override
  String get likeUsOnFacebook => 'Like us on Facebook';

  @override
  String get line => 'Line';

  @override
  String get loading => 'Loading...';

  @override
  String get login => 'Login';

  @override
  String get loginSuccess => 'Login successful!';

  @override
  String get logout => 'Logout';

  @override
  String get logoutConfirmation => 'Are you sure you want to logout?';

  @override
  String get logoutConfirmationDescription =>
      'Are you sure you want to logout?';

  @override
  String get lostAccessToEmail => 'Lost access to your email?';

  @override
  String get mahfaztiPro => 'Mahfazti Pro';

  @override
  String get manage => 'Manage';

  @override
  String get manageYourMoneyEasily => 'Manage your money easily';

  @override
  String get minutesAgo => 'm ago';

  @override
  String get monthlyBudget => 'Monthly Budget';

  @override
  String get monthlyBudgetAmount => 'Monthly Budget Amount';

  @override
  String get monthlyExpenses => 'Monthly Expenses';

  @override
  String get monthlyIncome => 'Monthly Income';

  @override
  String get mostPopular => 'Most Popular';

  @override
  String get name => 'Name';

  @override
  String get netSavings => 'Net Savings';

  @override
  String get netflixSubscription => 'Netflix Subscription';

  @override
  String newCodeSentTo(Object email) {
    return 'New code sent to $email';
  }

  @override
  String get newEmailAddressHint => 'New email address';

  @override
  String get newPasscode => 'New passcode';

  @override
  String get next => 'Next';

  @override
  String get noCategoriesAvailable => 'No categories available';

  @override
  String get noData => 'No data';

  @override
  String get noDataAvailable => 'No data available';

  @override
  String get noDataInPeriod => 'No data in this period';

  @override
  String get noExpensesInPeriod => 'No expenses in this period';

  @override
  String get noExpensesThisMonth => 'No expenses this month';

  @override
  String get noIncomeInPeriod => 'No income in this period';

  @override
  String get noMatchingTransactions => 'No matching transactions';

  @override
  String get noTransactions => 'No transactions yet';

  @override
  String get notNow => 'Not now';

  @override
  String get notifications => 'Notifications';

  @override
  String get onlinePurchase => 'Online Purchase';

  @override
  String get overBudget => 'Over Budget';

  @override
  String get passcodeChangedSuccess => 'Passcode changed successfully!';

  @override
  String get passcodeChangedSuccessfully =>
      'Your passcode has been changed successfully.';

  @override
  String get passcodeMustBe6Digits => 'Passcode must be 6 digits';

  @override
  String get passcodeUpdated => 'Passcode updated!';

  @override
  String get passcodesDoNotMatch => 'Passcodes do not match';

  @override
  String get password => 'Password';

  @override
  String get pasteCode => 'Paste code';

  @override
  String get paymentMethods => 'Payment Methods';

  @override
  String get permanentlyDeleteYourAccount => 'Permanently delete your account';

  @override
  String get personalDetails => 'Personal Details';

  @override
  String get phone => 'Phone';

  @override
  String get phoneNumber => 'Phone Number';

  @override
  String get planDescription =>
      'Set your budget and track your progress towards your financial goals';

  @override
  String get planYourFuture => 'Plan Your Future';

  @override
  String get plansAndSubscriptions => 'Plans & Subscriptions';

  @override
  String get plansAndSubscriptionsSubtitle =>
      'Choose the plan that fits your needs';

  @override
  String get pleaseConfirmNewPasscode => 'Please confirm your new passcode';

  @override
  String get pleaseEnterCurrentPasscode => 'Please enter your current passcode';

  @override
  String get pleaseEnterFullName => 'Please enter your full name';

  @override
  String get pleaseEnterNewPasscode => 'Please enter a new passcode';

  @override
  String get pleaseEnterPhoneNumber => 'Please enter your phone number';

  @override
  String get pleaseEnterUserName => 'Please enter a username';

  @override
  String get pleaseFillAllFields => 'Please fill all fields';

  @override
  String get previous => 'Previous';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get profile => 'Profile';

  @override
  String get profileSettings => 'Profile Settings';

  @override
  String get profileUpdatedSuccess => 'Profile updated successfully!';

  @override
  String get quickFacts => 'Quick Facts';

  @override
  String get rateUsOnAppStorePlayStore => 'Rate us on App Store/Play Store';

  @override
  String get recentTransactions => 'Recent Transactions';

  @override
  String get recoveryEnterUsernameOrEmail =>
      'Enter your username or email address to recover your account.';

  @override
  String get recurringInterval => 'Interval';

  @override
  String get recurringTransaction => 'Recurring Transaction';

  @override
  String get recurringTransactionDescription =>
      'Repeat this transaction automatically';

  @override
  String get register => 'Register';

  @override
  String get registrationCompletedSuccessfully =>
      'Registration completed successfully!';

  @override
  String get registrationFailed => 'Registration failed';

  @override
  String get remainingBudget => 'Remaining Budget';

  @override
  String get reports => 'Reports';

  @override
  String get resendCode => 'Resend code';

  @override
  String get resendCodeIn => 'Resend code in';

  @override
  String resendIn(Object time) {
    return 'Resend in $time';
  }

  @override
  String get resending => 'Resending...';

  @override
  String get reset => 'Reset';

  @override
  String get resetPasscode => 'Reset Passcode';

  @override
  String get resetPasscodeDescription =>
      'A new verification code will be sent to your email.';

  @override
  String get salaryDeposit => 'Salary Deposit';

  @override
  String get save => 'Save';

  @override
  String get save35 => 'Save 35%';

  @override
  String get search => 'Search';

  @override
  String get searchTransactions => 'Search transactions...';

  @override
  String get seconds => 'seconds';

  @override
  String get security => 'Security';

  @override
  String get seeAll => 'See All';

  @override
  String get selectCategory => 'Select category';

  @override
  String get selectCurrency => 'Select Currency';

  @override
  String get selectCurrencyDescription =>
      'Choose the currency you want to use in your wallet';

  @override
  String get selectCurrencyWarning => 'Please select a currency';

  @override
  String get selectDisplayTheme => 'Select display theme';

  @override
  String get selectLanguage => 'Select Language';

  @override
  String get send => 'Send';

  @override
  String get sendVerificationCode => 'Send verification code';

  @override
  String get sendingVerificationCode => 'Sending verification code...';

  @override
  String get setMonthlyBudget => 'Set Monthly Budget';

  @override
  String get setPasscodeDescription =>
      'Set a passcode for your account. You will be able to log in with this passcode.';

  @override
  String get setPasscodeTitle => 'Set a passcode';

  @override
  String get settings => 'Settings';

  @override
  String get signWithFaceIDFingerprint => 'Sign with Face ID/Fingerprint';

  @override
  String get skip => 'Skip';

  @override
  String get somethingWentWrong => 'Something went wrong';

  @override
  String get sort => 'Sort';

  @override
  String get subscribeNow => 'Subscribe Now';

  @override
  String get subscription => 'Subscription';

  @override
  String get spendingInsights => 'Spending Insights';

  @override
  String get spendingOverview => 'Spending Overview';

  @override
  String get spent => 'Spent';

  @override
  String get start => 'Start';

  @override
  String get system => 'System';

  @override
  String get termsConditions => 'Terms & Conditions';

  @override
  String get thisMonth => 'This Month';

  @override
  String get time => 'Time';

  @override
  String get title => 'Title';

  @override
  String get to => 'To';

  @override
  String get today => 'Today';

  @override
  String get topCategories => 'Top Categories';

  @override
  String get topSpendingCategories => 'Top Spending Categories';

  @override
  String get totalBalance => 'Total Balance';

  @override
  String get totalExpenses => 'Total Expenses';

  @override
  String get totalIncome => 'Total Income';

  @override
  String get trackDescription =>
      'Record all your expenses and income in one place with full details';

  @override
  String get trackEveryMove => 'Track Every Move';

  @override
  String get trackSpendingHabits => 'Track your spending habits';

  @override
  String get transactionDeletedSuccess => 'Transaction deleted successfully!';

  @override
  String get transactionUpdatedSuccess => 'Transaction updated successfully!';

  @override
  String get transactions => 'Transactions';

  @override
  String transactionsCount(Object count) {
    return '$count transaction';
  }

  @override
  String transactionsCount_plural(Object count) {
    return '$count transactions';
  }

  @override
  String get transfer => 'Transfer';

  @override
  String get tryAgain => 'Try Again';

  @override
  String get tryAdjustingYourSearch => 'Try adjusting your search';

  @override
  String get tryReducingExpenses =>
      'Try reducing entertainment and dining expenses.';

  @override
  String get underBudget => 'Under Budget';

  @override
  String get update => 'Update';

  @override
  String get updateYour6DigitPasscode => 'Update your 6-digit passcode';

  @override
  String get updateYourPersonalInformation =>
      'Update your personal information';

  @override
  String get useBiometricAuthentication => 'Use biometric authentication';

  @override
  String useBiometricQuestion(Object biometricName) {
    return 'Use $biometricName?';
  }

  @override
  String get user => 'User';

  @override
  String get userEmail => 'john.doe@email.com';

  @override
  String get userName => 'Username';

  @override
  String get userNotFound => 'User not found';

  @override
  String get usernameOrEmail => 'Username or email';

  @override
  String verificationCodeResentTo(Object email) {
    return 'Verification code resent to $email';
  }

  @override
  String verificationCodeSent(Object email) {
    return 'Verification code sent to $email';
  }

  @override
  String get verifyCodeFailed => 'Failed to verify the code';

  @override
  String get verifyItsYouBeforeChangingEmail =>
      'Verify it\'s you before changing your email';

  @override
  String get verifyNewEmail => 'Verify new email';

  @override
  String get verifyNewEmailDescription =>
      'Enter the 6-digit code sent to your new email';

  @override
  String get verifyYourEmail => 'Verify your email';

  @override
  String get voiceAnalysisFailed => 'Voice analysis failed';

  @override
  String get vsLastMonth => 'vs Last Month';

  @override
  String get welcome => 'Welcome to Mahfazti';

  @override
  String get welcomeBack => 'Welcome back,';

  @override
  String get welcomeDescription =>
      'Your personal app for managing expenses and savings easily and flexibly';

  @override
  String get whatIsYourEmail => 'What is your email?';

  @override
  String get withdraw => 'Withdraw';

  @override
  String get withdrawalAddedSuccess => 'Withdrawal added successfully!';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get retry => 'Retry';

  @override
  String get noInternet => 'No Internet Connection';

  @override
  String get checkInternet =>
      'Please check your internet connection and try again.';

  @override
  String get serverError => 'Server Error';

  @override
  String get serverErrorDesc =>
      'Something went wrong on our end. Please try again later.';

  @override
  String get errorOccurred => 'An Error Occurred';

  @override
  String get wallet => 'Wallet';

  @override
  String get insights => 'INSIGHTS';

  @override
  String get orContinueWith => 'or continue with';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get continueWithFacebook => 'Continue with Facebook';

  @override
  String get signInSubtitle =>
      'Welcome back! Please enter your details to sign in.';

  @override
  String get signUpSubtitle =>
      'Create an account to start managing your money easily.';

  @override
  String get resetPasswordTitle => 'Reset Password';

  @override
  String get resetPasswordSubtitle =>
      'Enter your email address to receive a recovery code.';

  @override
  String get enterNewPassword => 'Enter New Password';

  @override
  String get setNewPasswordDescription =>
      'Choose a strong password with at least 8 characters.';

  @override
  String get passwordResetSuccess =>
      'Password reset successfully! Please sign in.';

  @override
  String get stepEmail => 'Email';

  @override
  String get stepOtp => 'Verification';

  @override
  String get stepProfile => 'Security';

  @override
  String get changeEmail => 'Change Email';

  @override
  String get passwordMinLength => 'Password must be at least 8 characters';

  @override
  String get fullNameRequired => 'Full name is required';

  @override
  String get emailRequired => 'Email is required';

  @override
  String get validEmailRequired => 'Please enter a valid email address';

  @override
  String get passwordRequired => 'Password is required';

  @override
  String get digitCodeRequired => 'Please enter the 6-digit code';

  @override
  String get appLock => 'App Lock';

  @override
  String get appLockSubtitle => 'Protect with biometric or device lock';

  @override
  String get appLockDeviceNotSupported =>
      'Device lock is not supported or set up on this device';

  @override
  String get appLockPrompt => 'Authenticate to access Mahfazti';

  @override
  String get appLockUnlock => 'Unlock';

  @override
  String get appLockLockedTitle => 'Mahfazti is Locked';

  @override
  String get appLockLockedMessage =>
      'Authenticate to access your wallet and transactions';

  @override
  String get budgets => 'Budgets';

  @override
  String get subscriptions => 'Subscriptions';

  @override
  String get userProfile => 'User Profile';

  @override
  String get nameTooShort => 'Name is too short';

  @override
  String get accountDetails => 'Account Details';

  @override
  String get emailCannotBeChanged =>
      'Email is linked to your account for security and cannot be changed.';

  @override
  String get sessionExpired => 'Session expired. Please log in again.';

  @override
  String get listening => 'Listening...';

  @override
  String get voice => 'Voice';

  @override
  String get serverConnectionFailed => 'Failed to connect to server';

  @override
  String get allAccounts => 'All Accounts';

  @override
  String get banqueMisr => 'Banque Misr';

  @override
  String get cashWallet => 'Cash Wallet';

  @override
  String get cash => 'Cash';

  @override
  String get vodafoneCash => 'Vodafone Cash';

  @override
  String get justNow => 'Just now';

  @override
  String get oneHourAgo => '1h ago';

  @override
  String get twoHoursAgo => '2h ago';

  @override
  String get twoDaysAgo => '2d ago';

  @override
  String get oneMonthAgo => '1mo ago';

  @override
  String get balance => 'Balance';

  @override
  String get lastMonth => 'Last Month';

  @override
  String get byMonth => 'By Month...';

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get selectDateRange => 'Select date range';

  @override
  String get switchWallet => 'Switch wallet';

  @override
  String get switchAccount => 'Switch account';

  @override
  String get receipt => 'Receipt';

  @override
  String get aiReceiptScanner => 'AI Receipt Scanner';

  @override
  String get aiReceiptScannerDesc =>
      'Scan or upload any paper receipt, and AI will automatically extract amount, date, and category!';

  @override
  String get manual => 'Manual';

  @override
  String get camera => 'Camera';

  @override
  String get aiCameraComingSoon => 'AI Camera OCR will be available soon!';

  @override
  String get more => 'More';

  @override
  String daysCount(Object count) {
    return '$count days';
  }

  @override
  String get selectMonth => 'Select Month';

  @override
  String get myWallets => 'My Wallets';

  @override
  String get main => 'Main';

  @override
  String get tapToManageWallets => 'Tap to manage wallets';

  @override
  String get manageWallets => 'Manage wallets';

  @override
  String get autoTrackSpendingTitle => 'Track spending automatically';

  @override
  String get autoTrackSpendingSubtitle =>
      'Log your purchases and transactions automatically from bank SMS and notifications accurately.';

  @override
  String get setUpNow => 'Set Up';

  @override
  String get autoSyncComingSoon => 'Automatic sync will be available soon! 🚀';

  @override
  String get addSalaryIncomeTitle => 'Add your salary & income';

  @override
  String get addSalaryIncomeSubtitle =>
      'Set the date of your monthly income to forecast cash flow and plan your savings early.';

  @override
  String get addSalary => 'Add Salary';

  @override
  String get organizeAccountsTitle => 'Organize your accounts';

  @override
  String get organizeAccountsSubtitle =>
      'Combine your bank cards, e-wallets, and cash in one place to monitor your total wealth in real time.';

  @override
  String get addAccount => 'Add Account';

  @override
  String get setMonthlyBudgetPromptTitle => 'Set a monthly budget';

  @override
  String get setMonthlyBudgetPromptSubtitle =>
      'Set a monthly spending limit and track how much is left.';

  @override
  String get getStartedRecordTxTitle => 'Record a transaction';

  @override
  String get getStartedRecordTxSubtitle =>
      'Log your first expense or income to start tracking your balance.';

  @override
  String get getStartedRecordTxAction => 'Add transaction';

  @override
  String get getStartedExploreInsightsTitle => 'Explore your insights';

  @override
  String get getStartedExploreInsightsSubtitle =>
      'See where your money goes with clear spending breakdowns.';

  @override
  String get getStartedExploreInsightsAction => 'View insights';

  @override
  String get createBudget => 'Create Budget';

  @override
  String get budgetAlertsComingSoon => 'Coming soon: Smart budgets & alerts 🎯';

  @override
  String get tapToSetMonthlyBudget => 'Tap to set monthly budget';

  @override
  String get setBudget => 'Set Budget';

  @override
  String get notSet => 'Not set';

  @override
  String get overLimit => 'Over limit';

  @override
  String walletsCount(Object count) {
    return '$count wallets';
  }

  @override
  String get accounts => 'Accounts';

  @override
  String get balanced => 'Balanced';

  @override
  String get balancedSpending => 'Balanced spending';

  @override
  String get viewCategories => 'View categories';

  @override
  String get cashFlow => 'Cash Flow';

  @override
  String savedPercent(Object percent) {
    return '+$percent% saved';
  }

  @override
  String get deficit => '-Deficit';

  @override
  String get positiveFlowMonth => 'Liquidity surplus this month';

  @override
  String get negativeFlowMonth => 'Deficit in monthly cash flow';

  @override
  String get incoming => 'In';

  @override
  String get outgoing => 'Out';

  @override
  String get dueToday => 'Today!';

  @override
  String get dueTomorrow => 'Tomorrow';

  @override
  String dueInDays(int days) {
    return 'Due in $days days';
  }

  @override
  String renewalDayNotice(Object count, Object day) {
    return 'Due on day $day • out of $count subscriptions';
  }

  @override
  String get billsAndSubscriptions => 'Bills & Subscriptions';

  @override
  String get noUpcomingBills => 'No upcoming bills due';

  @override
  String get financialInsights => 'Financial Insights';

  @override
  String get fullAnalytics => 'Full analytics';

  @override
  String get tapToAddFirstExpense =>
      'Tap + or use voice to add your first expense';

  @override
  String get cannotTransferSameAccount => 'Cannot transfer to the same account';

  @override
  String get transferSuccess => 'Transfer completed successfully 🚀';

  @override
  String get newTransaction => 'New Transaction';

  @override
  String get transferFrom => 'Transfer From';

  @override
  String get fromWallet => 'From';

  @override
  String get transferTo => 'Transfer To';

  @override
  String get toWallet => 'To';

  @override
  String get selectWalletAccount => 'Select Wallet / Account';

  @override
  String get walletAccount => 'Wallet / Account';

  @override
  String get noteDescriptionOptional => 'Note / Description (optional)...';

  @override
  String get confirmTransfer => 'Confirm Transfer';

  @override
  String get bankAccount => 'Bank Account';

  @override
  String get cashWalletType => 'Cash Wallet';

  @override
  String get eWalletType => 'E-Wallet';

  @override
  String get savingsVaultType => 'Savings Vault';

  @override
  String get addNewAccount => 'Add New Account';

  @override
  String get accountNameHint => 'Account Name (e.g. Banque Misr)';

  @override
  String get initialBalance => 'Initial Balance';

  @override
  String get accountType => 'Account Type';

  @override
  String get pleaseEnterAccountName => 'Please enter account name';

  @override
  String get accountAddedSuccess => 'Account added successfully 💳';

  @override
  String get saveAccount => 'Save Account';

  @override
  String get selectActiveWallet => 'Select Active Wallet';

  @override
  String get manageAccounts => 'Manage Accounts';

  @override
  String get manageAccountsSubtitle =>
      'Manage your cash, bank, and digital wallets';

  @override
  String get mainAcc => 'Main Acc';

  @override
  String get active => 'Active';

  @override
  String setAsMainSuccess(Object name) {
    return '$name set as main account ⭐';
  }

  @override
  String get setAsMain => 'Set as Main';

  @override
  String get selected => 'Selected';

  @override
  String get selectAction => 'Select';

  @override
  String get setMonthlyBudgetSpending =>
      'Set your spending target for this month';

  @override
  String get pleaseEnterValidAmount => 'Please enter a valid amount';

  @override
  String get saveBudget => 'Save Budget';

  @override
  String get monthlyBudgetRemoved => 'Monthly budget removed';

  @override
  String get removeMonthlyBudget => 'Remove Monthly Budget';

  @override
  String budgetForCategory(Object name) {
    return 'Budget for $name';
  }

  @override
  String get setCategorySpendingLimit => 'Set spending limit for this category';

  @override
  String get categoryBudgetUpdated => 'Category budget updated';

  @override
  String get newCategory => 'New Category';

  @override
  String get addNewCategorySubtitle => 'Add a new category with a budget limit';

  @override
  String get setOrEditOverallMonthlyLimit =>
      'Set or edit overall monthly limit';

  @override
  String get addCategoryToTrackSubtitle =>
      'Add a new category to track its spending & budget';

  @override
  String get categoryName => 'Category Name';

  @override
  String get categoryNameHint => 'e.g. Subscriptions, Transport';

  @override
  String get budgetLimitOptional => 'Budget Limit (optional)';

  @override
  String get pleaseEnterCategoryName => 'Please enter category name';

  @override
  String get categoryAddedSuccess => 'Category added successfully';

  @override
  String get addCategory => 'Add Category';

  @override
  String get deleteCategory => 'Delete Category';

  @override
  String confirmDeleteCategory(Object name) {
    return 'Are you sure you want to delete category \"$name\" from budget?';
  }

  @override
  String get categoryDeletedSuccess => 'Category deleted successfully';

  @override
  String currentLimitAmount(Object amount) {
    return 'Current limit: $amount';
  }

  @override
  String get noLimitSet => 'No limit set';

  @override
  String get editBudget => 'Edit Budget';

  @override
  String get monthlySpendingBudget => 'Monthly Spending Budget';

  @override
  String ofMonthlyBudget(Object amount) {
    return 'of $amount';
  }

  @override
  String get overBudgetExclamation => 'Over budget!';

  @override
  String get dailySafeSpend => 'Daily Safe Spend';

  @override
  String get day => 'day';

  @override
  String get totalSpentThisMonth => 'total spent this month';

  @override
  String get setLimitToTrackSafeSpend =>
      'Set a limit to track remaining & safe spend';

  @override
  String get categoryBudgets => 'Category Budgets';

  @override
  String get tapToEdit => 'Tap to edit';

  @override
  String spentAmount(Object amount) {
    return 'Spent $amount';
  }

  @override
  String limitAmount(Object amount) {
    return 'Limit: $amount';
  }

  @override
  String get limitNotSet => 'Limit: Not set';

  @override
  String get subscriptionsAndBills => 'Subscriptions & Bills';

  @override
  String get newSubscription => 'New Subscription';

  @override
  String get trackRecurringBillsSubtitle =>
      'Easily track your recurring bills & subs';

  @override
  String get subscriptionTitleHint => 'Title (e.g. Netflix)';

  @override
  String get subscriptionDayHint => 'Day';

  @override
  String get ofMonthSuffix => 'of mo';

  @override
  String get monthly => 'Monthly';

  @override
  String get yearly => 'Yearly';

  @override
  String get pleaseEnterSubscriptionTitleAndAmount =>
      'Please enter title and amount';

  @override
  String get subscriptionAddedSuccess => 'Subscription added successfully';

  @override
  String get saveSubscription => 'Save Subscription';

  @override
  String get deleteSubscription => 'Delete Subscription';

  @override
  String get subscriptionDeletedSuccess => 'Subscription deleted';

  @override
  String get monthlyRecurringCosts => 'Monthly Recurring Costs';

  @override
  String activeSubscriptionsCount(Object count) {
    return '$count active';
  }

  @override
  String get perMonth => '/ month';

  @override
  String get perYear => '/ year';

  @override
  String nextDueBill(Object title) {
    return 'Next due: $title';
  }

  @override
  String get dueTodayExclamation => 'Due today!';

  @override
  String dueInDaysWithDay(Object day, Object days) {
    return 'In $days days (day $day of mo)';
  }

  @override
  String get activeSubscriptions => 'Active Subscriptions';

  @override
  String get addNewSubscriptionAction => '+ Add new';

  @override
  String dayOfMonthFormatted(Object day) {
    return 'Day $day of month';
  }

  @override
  String get weInternet => 'WE Internet';

  @override
  String get gym => 'Gym';

  @override
  String get budgetUpdatedSuccessfully => 'Budget updated successfully';

  @override
  String get confirm => 'Confirm';

  @override
  String get customRangeDots => 'Custom Range...';

  @override
  String get setAction => 'Set';

  @override
  String inDaysFormatted(Object days) {
    return 'In $days days';
  }

  @override
  String get yrUnit => 'yr';

  @override
  String get moUnit => 'mo';

  @override
  String get selectWalletOrAccount => 'Select Wallet / Account';

  @override
  String get walletOrAccount => 'Wallet / Account';

  @override
  String get noteOrDescriptionOptional => 'Note / Description (optional)...';

  @override
  String get selectActionKey => 'Select';

  @override
  String get addNewAccountOrWallet => 'Add New Account';

  @override
  String get viewAll => 'View all';

  @override
  String get remainingMonth => 'Remaining';

  @override
  String get perDay => '/ day';

  @override
  String daysCountInParens(Object count) {
    return '($count days)';
  }

  @override
  String dueDayWithBillsCount(Object count, Object day) {
    return 'Due day $day • $count bills';
  }

  @override
  String minutesAgoPlural(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '${count}m ago',
      one: '1m ago',
    );
    return '$_temp0';
  }

  @override
  String hoursAgoPlural(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '${count}h ago',
      two: '2h ago',
      one: '1h ago',
    );
    return '$_temp0';
  }

  @override
  String daysAgoPlural(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '${count}d ago',
      two: '2d ago',
      one: '1d ago',
    );
    return '$_temp0';
  }

  @override
  String get manageCategories => 'Manage Categories';

  @override
  String get manageCategoriesSubtitle => 'View and manage expense categories';

  @override
  String categoryExpensesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count expenses',
      one: '1 expense',
      zero: '0 expenses',
    );
    return '$_temp0';
  }

  @override
  String get searchCategories => 'Search categories...';

  @override
  String get noCategoriesFound => 'No categories found';

  @override
  String get restorePurchases => 'Restore Purchases';

  @override
  String get restoringPurchases => 'Restoring purchases...';

  @override
  String get subscriptionSuccess =>
      'Subscription activated successfully! Welcome to Mahfazti Pro.';

  @override
  String get subscriptionFailed => 'Purchase failed or was canceled.';

  @override
  String get noPurchasesToRestore => 'No active purchases found to restore.';

  @override
  String get upgradeToPro => 'Upgrade to Pro';

  @override
  String get purchasing => 'Processing purchase...';

  @override
  String get storeUnavailable =>
      'In-app purchases are not available at this moment.';

  @override
  String get loadingPrices => 'Loading store prices...';

  @override
  String get cancelSubscription => 'Cancel Subscription';

  @override
  String get subscriptionCanceled => 'Subscription canceled successfully';

  @override
  String get cancelSubscriptionConfirm =>
      'Are you sure you want to cancel your active subscription?';

  @override
  String get selectFinancialAccount => 'Select Financial Account';

  @override
  String get editMetalCard => 'Edit metal card';

  @override
  String get zeroBalance => 'Zero balance';

  @override
  String get priceUnavailable => 'Price unavailable';

  @override
  String get costBasis => 'Cost basis';

  @override
  String get livePrice => 'Live price';

  @override
  String get cachedPrice => 'Cached price';

  @override
  String get currentValue => 'CURRENT VALUE';

  @override
  String get sincePurchase => 'since purchase';

  @override
  String get valueOverTime => 'VALUE OVER TIME';

  @override
  String get couldNotLoadValueHistory => 'Could not load value history';

  @override
  String get notEnoughHistoryYet => 'Not enough history yet';

  @override
  String get yourHolding => 'YOUR HOLDING';

  @override
  String get marketPrice => 'Market price';

  @override
  String get noHoldingsRecordedYet => 'No holdings recorded yet';

  @override
  String get grams => 'grams';

  @override
  String get g => 'g';

  @override
  String get priceLive => 'Price live';

  @override
  String get unavailable => 'Unavailable';

  @override
  String get cached => 'Cached';

  @override
  String get sincePurchase2 => 'Since purchase';

  @override
  String get costBasisValuation => 'Cost basis valuation';

  @override
  String get unavailable2 => 'Unavailable';

  @override
  String get marketPriceG => 'MARKET PRICE / G';

  @override
  String get youPaidG => 'YOU PAID / G';

  @override
  String get noPurchases => 'No purchases';

  @override
  String get lastPurchase => 'Last purchase';

  @override
  String get yourGold => 'Your gold';

  @override
  String get yourSilver => 'Your silver';

  @override
  String get noMetalQuantitiesRecordedYet => 'No metal quantities recorded yet';

  @override
  String get recentActivity => 'RECENT ACTIVITY';

  @override
  String get activity => 'Activity';

  @override
  String get showLess => 'Show less';

  @override
  String get seeAll2 => 'See all ›';

  @override
  String get noActivityRecordedYet => 'No activity recorded yet';

  @override
  String get buy => 'Buy';

  @override
  String get sellGift => 'Sell / gift';

  @override
  String get buyNewQuantity => 'Buy New Quantity';

  @override
  String get karat => 'Karat';

  @override
  String get weightInGrams => 'Weight in Grams';

  @override
  String get eG105 => 'e.g. 10.5';

  @override
  String get purchasePricePerGram => 'Purchase Price per Gram';

  @override
  String get enterThePricePaidOnThat => 'Enter the price paid on that date';

  @override
  String get eG3800 => 'e.g. 3800';

  @override
  String get totalAmount => 'Total Amount:';

  @override
  String get fundingSource => 'Funding Source';

  @override
  String get notFromAnAccountIndependent => 'Not from an account (Independent)';

  @override
  String get selectedAccount => 'Selected Account';

  @override
  String get date2 => 'Date:';

  @override
  String get notesOptional => 'Notes (optional)';

  @override
  String get enterAValidWeight => 'Enter a valid weight';

  @override
  String get confirmPurchase => 'Confirm Purchase';

  @override
  String get noAvailableMetalToSell => 'No available metal to sell';

  @override
  String get sellDisposeMetal => 'Sell / Dispose Metal';

  @override
  String get selectKarat => 'Select Karat';

  @override
  String get weightToSellDispose => 'Weight to Sell/Dispose';

  @override
  String get available => 'Available:';

  @override
  String get saleWithProceeds => 'Sale with proceeds';

  @override
  String get givenAwayFree => 'Given away (Free)';

  @override
  String get actualAmountReceived => 'Actual Amount Received';

  @override
  String get eG40000 => 'e.g. 40000';

  @override
  String get destinationFinancialAccount => 'Destination Financial Account';

  @override
  String get notIntoAnAccountIndependent => 'Not into an account (Independent)';

  @override
  String get enterReceivedAmount => 'Enter received amount';

  @override
  String get confirmOperation => 'Confirm Operation';

  @override
  String get deleteOperation => 'Delete Operation?';

  @override
  String get thisTransactionWillBeDeletedAnd =>
      'This transaction will be deleted and linked balances will be adjusted.';

  @override
  String get deleteOperation2 => 'Delete Operation';

  @override
  String get deleteOperation3 => 'Delete Operation?';

  @override
  String get britishPound => 'British Pound';

  @override
  String get pleaseEnterCardName => 'Please enter card name';

  @override
  String get pleaseEnterValidSellingPrice => 'Please enter valid selling price';

  @override
  String get changesSavedSuccessfully => 'Changes saved successfully';

  @override
  String get name2 => 'Name *';

  @override
  String get cardName => 'Card Name';

  @override
  String get currency2 => 'Currency *';

  @override
  String get weightGrams => 'Weight (grams)';

  @override
  String get boughtMoreOrSoldSomeAdd =>
      'Bought more or sold some? Add a purchase from the asset screen — each one keeps its own price and date.';

  @override
  String get karatPurity => 'Karat (purity) *';

  @override
  String get v21k21IsTheMostCommon =>
      '21K (21 عيار) is the most common in Egypt.';

  @override
  String get v925SilverIsTheMostCommon =>
      '925 silver is the most common standard.';

  @override
  String get todaySPricePerGram => 'Today\'s price per gram *';

  @override
  String get updatePriceAutomatically => 'Update price automatically';

  @override
  String get usesTheLiveMarketPriceAnd =>
      'Uses the live market price and refreshes on a schedule. Turn off to set your own price.';

  @override
  String get estimatedValue => 'Estimated value';

  @override
  String get hideFromTotals => 'Hide from totals';

  @override
  String get excludeThisFromNetWorth => 'Exclude this from net worth.';

  @override
  String get selectCurrency2 => 'Select currency';

  @override
  String get searchCurrencies => 'Search currencies';

  @override
  String get areYouSureYouWantTo =>
      'Are you sure you want to delete this metal card and all its transactions?';

  @override
  String get confirmDelete => 'Confirm Delete';

  @override
  String get car => 'Car';

  @override
  String get realEstate => 'Real Estate';

  @override
  String get business => 'Business';

  @override
  String get moneyMarketFund => 'Money Market Fund';

  @override
  String get personalAsset => 'Personal Asset';

  @override
  String get hiddenFromWealth => 'Hidden from Wealth';

  @override
  String get assetSettings => 'Asset Settings';

  @override
  String get manualNoValuationYet => 'Manual (No valuation yet)';

  @override
  String get totalDeposited => 'Total Deposited';

  @override
  String get investedCapital => 'Invested Capital';

  @override
  String get purchasePrice => 'Purchase Price';

  @override
  String get currentMarketValue => 'Current Market Value';

  @override
  String get manualValuation => 'Manual Valuation';

  @override
  String get valueDifference => 'Value Difference';

  @override
  String get lastValuation => 'Last valuation:';

  @override
  String get operatingPerformance => 'Operating Performance';

  @override
  String get revenuesExpensesFromRunningTheAsset =>
      'Revenues & expenses from running the asset, linked to financial accounts without changing market value.';

  @override
  String get revenues => 'Revenues';

  @override
  String get expenses => 'Expenses';

  @override
  String get netOperating => 'Net Operating';

  @override
  String get capitalMovements => 'Capital Movements';

  @override
  String get fundsTransferredBetweenFinancialWalletsAnd =>
      'Funds transferred between financial wallets and the asset (invested capital or distributions), independent of operating income and expenses.';

  @override
  String get initialCapital => 'Initial Capital';

  @override
  String get additionsTopUp => 'Additions / Top up';

  @override
  String get withdrawals => 'Withdrawals';

  @override
  String get netInvestedCapital => 'Net Invested Capital:';

  @override
  String get fundPerformance => 'Fund Performance';

  @override
  String get estYield => 'Est. Yield';

  @override
  String get theAnnouncedRateIsAnEstimate =>
      'The announced rate is an estimate only. Update real value via \"Update Value\" or fund statements.';

  @override
  String get topUp => 'Top up';

  @override
  String get update2 => 'Update';

  @override
  String get income2 => 'Income';

  @override
  String get expense2 => 'Expense';

  @override
  String get addCapital => 'Add Capital';

  @override
  String get transferMoneyFromAWalletInto =>
      'Transfer money from a wallet into capital';

  @override
  String get withdrawCapitalToWallet => 'Withdraw Capital to Wallet';

  @override
  String get withdrawCapitalBackToAFinancial =>
      'Withdraw capital back to a financial account';

  @override
  String get sellBusinessAsset => 'Sell Business / Asset';

  @override
  String get sellAsset => 'Sell Asset';

  @override
  String get recordSaleAmountAndTransferTo =>
      'Record sale amount and transfer to financial account';

  @override
  String get editAsset => 'Edit Asset';

  @override
  String get deleteAsset => 'Delete Asset';

  @override
  String get historyTransactions => 'History & Transactions';

  @override
  String get records => 'records';

  @override
  String get noTransactionsRecordedYet => 'No transactions recorded yet';

  @override
  String get valuation => 'Valuation';

  @override
  String get income3 => 'Income';

  @override
  String get expense3 => 'Expense';

  @override
  String get topUp2 => 'Top up';

  @override
  String get withdraw2 => 'Withdraw';

  @override
  String get addCapital2 => 'Add Capital';

  @override
  String get withdrawCapital => 'Withdraw Capital';

  @override
  String get assetPurchase => 'Asset Purchase';

  @override
  String get assetSale => 'Asset Sale';

  @override
  String get delete2 => 'Delete';

  @override
  String get updateAssetValuation => 'Update Asset Valuation';

  @override
  String get recordYourEstimatedCurrentValuationOf =>
      'Record your estimated current valuation of this asset.';

  @override
  String get saveValuation => 'Save Valuation';

  @override
  String get assetValuationUpdate => 'Asset Valuation Update';

  @override
  String get valuationUpdatedSuccessfully => 'Valuation updated successfully';

  @override
  String get rentalIncome => 'Rental Income';

  @override
  String get operatingIncome => 'Operating Income';

  @override
  String get revenue => 'Revenue';

  @override
  String get recordOperatingIncome => 'Record Operating Income';

  @override
  String get operatingIncomeGoesIntoYourFinancial =>
      'Operating income goes into your financial wallet without increasing asset value.';

  @override
  String get receivingFinancialWallet => 'Receiving Financial Wallet';

  @override
  String get recordIncome => 'Record Income';

  @override
  String get incomeRecordedSuccessfully => 'Income recorded successfully';

  @override
  String get propertyMaintenance => 'Property Maintenance';

  @override
  String get carMaintenanceGas => 'Car Maintenance & Gas';

  @override
  String get operatingExpense => 'Operating Expense';

  @override
  String get recordOperatingExpense => 'Record Operating Expense';

  @override
  String get expenseIsPaidFromAFinancial =>
      'Expense is paid from a financial wallet and does not reduce asset valuation.';

  @override
  String get payingFinancialWallet => 'Paying Financial Wallet';

  @override
  String get recordExpense => 'Record Expense';

  @override
  String get expenseRecordedSuccessfully => 'Expense recorded successfully';

  @override
  String get topUpFund => 'Top up Fund';

  @override
  String get transferMoneyFromAWalletInto2 =>
      'Transfer money from a wallet into the fund, not a consumer expense.';

  @override
  String get sourceFinancialWallet => 'Source Financial Wallet';

  @override
  String get confirmTopUp => 'Confirm Top up';

  @override
  String get topUp3 => 'Top up';

  @override
  String get topUpSuccessful => 'Top up successful';

  @override
  String get withdrawFromFund => 'Withdraw from Fund';

  @override
  String get transferMoneyFromTheFundBack =>
      'Transfer money from the fund back to a wallet.';

  @override
  String get destinationFinancialWallet => 'Destination Financial Wallet';

  @override
  String get confirmWithdrawal => 'Confirm Withdrawal';

  @override
  String get withdrawal => 'Withdrawal';

  @override
  String get withdrawalSuccessful => 'Withdrawal successful';

  @override
  String get addBusinessCapital => 'Add Business Capital';

  @override
  String get capitalInjectionFromAFinancialAccount =>
      'Capital injection from a financial account into the business.';

  @override
  String get sourceFinancialAccount => 'Source Financial Account';

  @override
  String get confirmCapitalAdd => 'Confirm Capital Add';

  @override
  String get capitalInjection => 'Capital Injection';

  @override
  String get capitalAddedSuccessfully => 'Capital added successfully';

  @override
  String get withdrawCapitalToWallet2 => 'Withdraw Capital to Wallet';

  @override
  String get capitalDistributionFromBusinessBackInto =>
      'Capital distribution from business back into your financial account.';

  @override
  String get receivingFinancialAccount => 'Receiving Financial Account';

  @override
  String get confirmCapitalWithdrawal => 'Confirm Capital Withdrawal';

  @override
  String get capitalDistribution => 'Capital Distribution';

  @override
  String get capitalWithdrawnSuccessfully => 'Capital withdrawn successfully';

  @override
  String get recordSaleAmountAndReceivingFinancial =>
      'Record sale amount and receiving financial account while preserving history.';

  @override
  String get receivingFinancialWallet2 => 'Receiving Financial Wallet';

  @override
  String get confirmSale => 'Confirm Sale';

  @override
  String get assetSoldSuccessfully => 'Asset sold successfully';

  @override
  String get transferValueToDefaultWalletThen =>
      'Transfer value to default wallet then delete';

  @override
  String get writeOffDeleteOnly => 'Write off, delete only';

  @override
  String get assetDeletedSuccessfully => 'Asset deleted successfully';

  @override
  String get areYouSureYouWantTo2 =>
      'Are you sure you want to delete this transaction? Any financial effect will be reversed.';

  @override
  String get transactionDeleted => 'Transaction deleted';

  @override
  String get assetName => 'Asset Name';

  @override
  String get noteOptional => 'Note (Optional)';

  @override
  String get hideFromNetWorth => 'Hide from Net Worth';

  @override
  String get excludesFromWealthTotalsWhileKeeping =>
      'Excludes from Wealth totals while keeping card visible';

  @override
  String get settingsSaved => 'Settings saved';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get title2 => 'Title';

  @override
  String get noFinancialAccount => 'No Financial Account';

  @override
  String get noteOptional2 => 'Note (optional)...';

  @override
  String get editGold => 'Edit Gold';

  @override
  String get editSilver => 'Edit Silver';

  @override
  String get deleteGold => 'Delete gold';

  @override
  String get deleteSilver => 'Delete silver';

  @override
  String get deleteGoldQuestion => 'Delete Gold?';

  @override
  String get deleteSilverQuestion => 'Delete Silver?';

  @override
  String metalWeightKaratSummary(String weight, String karat) {
    return '$weight g · $karat';
  }

  @override
  String metalPaidTotal(String amount, String currency) {
    return 'Paid $amount $currency';
  }

  @override
  String metalKaratGold(String karat) {
    return '${karat}K gold';
  }

  @override
  String metalKaratSilver(String karat) {
    return '${karat}K silver';
  }

  @override
  String metalKaratWeightSummary(String karat, String weight) {
    return '${karat}K · $weight g';
  }

  @override
  String metalBoughtWeightKarat(String weight, String karat) {
    return 'Bought $weight g · ${karat}K';
  }

  @override
  String metalGiftedWeightKarat(String weight, String karat) {
    return 'Gifted $weight g · ${karat}K';
  }

  @override
  String metalSoldWeightKarat(String weight, String karat) {
    return 'Sold $weight g · ${karat}K';
  }

  @override
  String metalMarketPriceQuote(String price, String currency) {
    return 'Market: $price $currency';
  }

  @override
  String metalMaxWeight(String weight) {
    return 'Max $weight';
  }

  @override
  String metalValidWeightRange(String maxWeight) {
    return 'Enter a valid weight between 0 and ${maxWeight}g';
  }

  @override
  String assetWithdrawalExceedsBalance(
    String amount,
    String available,
    String currency,
  ) {
    return 'Withdrawal amount ($amount) exceeds available asset balance ($available $currency)';
  }

  @override
  String assetCurrentValuePrompt(String balance, String currency) {
    return 'Current asset value is $balance $currency. What would you like to do?';
  }

  @override
  String assetCurrencyMismatchNote(String currency) {
    return 'Note: Wallet currency differs from asset ($currency). Amount will be converted at live exchange rate.';
  }

  @override
  String get enUs => 'en_US';

  @override
  String get adjustBalance => 'Adjust Balance';

  @override
  String get currentBalance => 'Current Balance';

  @override
  String get newBalance => 'New Balance';

  @override
  String get updateBalance => 'Update Balance';

  @override
  String get bankAccount2 => 'Bank account';

  @override
  String get creditAccount => 'Credit account';

  @override
  String get eWallet => 'E-wallet';

  @override
  String get cash2 => 'Cash';

  @override
  String get none => 'None';

  @override
  String get selectEWallet => 'Select E-Wallet';

  @override
  String get selectYourMobileWalletToConfigure =>
      'Select your mobile wallet to configure it';

  @override
  String get accountIcon => 'Account icon';

  @override
  String get smsPhrases => 'SMS phrases';

  @override
  String get phraseToIdentifySms => 'Phrase to identify SMS';

  @override
  String get theDefaultAccountCannotBeDeleted =>
      'The default account cannot be deleted';

  @override
  String get deleteAccount => 'Delete account?';

  @override
  String get accountDeleted => 'Account deleted';

  @override
  String get accountName => 'Account Name';

  @override
  String get iconColor => 'Icon & Color';

  @override
  String get bankOrApp => 'Bank or app';

  @override
  String get provider => 'Provider';

  @override
  String get cardNumbers => 'Card numbers';

  @override
  String get countedInTotals => 'Counted in totals';

  @override
  String get addInstapayFeeAutomatically => 'Add InstaPay fee automatically';

  @override
  String get turnOffIfYourBankS =>
      'Turn off if your bank\'s SMS already includes the fee.';

  @override
  String get atmWithdrawalsLandHere => 'ATM withdrawals land here';

  @override
  String get cashYouWithdrawIsAddedTo =>
      'Cash you withdraw is added to this account. To move it, turn this on from the other one.';

  @override
  String get defaultAccount => 'Default account';

  @override
  String get details => 'Details';

  @override
  String get smsNumbers => 'SMS Numbers';

  @override
  String get forSmsTracking => 'For SMS tracking';

  @override
  String get addAnyNumberYourBankShows =>
      'Add any number your bank shows in its texts, exactly as it appears. When a message with that number arrives, the expense lands here automatically.';

  @override
  String get anyNumberFromYourBankS => 'Any number from your bank\'s text';

  @override
  String get typeItExactlyAsYourBank =>
      'Type it exactly as your bank writes it, any length. Add every number you see, from every account and card.';

  @override
  String get cannotTransferToSameAccount => 'Cannot transfer to same account';

  @override
  String get transferCompleted => 'Transfer completed 🚀';

  @override
  String get cash3 => 'Cash';

  @override
  String get selectCategory2 => 'Select Category';

  @override
  String get editTransaction => 'Edit Transaction';

  @override
  String get expense4 => 'Expense';

  @override
  String get fromAccount => 'From account';

  @override
  String get toAccount => 'To account';

  @override
  String get category2 => 'Category';

  @override
  String get noteDescription => 'Note / Description';

  @override
  String get pickDate => 'Pick date';

  @override
  String get selectCategory3 => 'Select Category';

  @override
  String get searchCategories2 => 'Search categories...';

  @override
  String get noMatchingCategoriesFound => 'No matching categories found';

  @override
  String get noCategoriesAvailable2 => 'No categories available';

  @override
  String get mostUsed => 'Most Used';

  @override
  String get others => 'Others';

  @override
  String get addCategory2 => 'Add Category';

  @override
  String get fromAccount2 => 'From Account';

  @override
  String get toAccount2 => 'To Account';

  @override
  String get selectAccount => 'Select Account';

  @override
  String get noAccountsAvailable => 'No accounts available';

  @override
  String get removeWidget => 'Remove widget?';

  @override
  String get remove => 'Remove';

  @override
  String get currentCarValue => 'Current Car Value';

  @override
  String get currentPropertyValue => 'Current Property Value';

  @override
  String get currentBusinessValue => 'Current Business Value';

  @override
  String get currentFundValue => 'Current Fund Value';

  @override
  String get currentAssetValue => 'Current Asset Value';

  @override
  String get monthlySpent => 'Monthly spent';

  @override
  String get lastValuation2 => 'Last valuation:';

  @override
  String get purchasePrice2 => 'Purchase price:';

  @override
  String get manualValuationTapForDetails =>
      'Manual valuation · Tap for details';

  @override
  String get topUp4 => 'Top up';

  @override
  String get withdraw3 => 'Withdraw';

  @override
  String get viewDetails => 'View Details';

  @override
  String get topUp5 => 'Top up';

  @override
  String get withdraw4 => 'Withdraw';

  @override
  String get updateValuation => 'Update Valuation';

  @override
  String get recordIncome2 => 'Record Income';

  @override
  String get recordExpense2 => 'Record Expense';

  @override
  String get editAccount => 'Edit Account';

  @override
  String get viewAssetDetails => 'View Asset Details';

  @override
  String get topUpFund2 => 'Top up Fund';

  @override
  String get withdrawFromFund2 => 'Withdraw from Fund';

  @override
  String get withdrawCapital2 => 'Withdraw Capital';

  @override
  String get spendingThisMonth => 'Spending this month';

  @override
  String get budgetLeft => 'Budget left';

  @override
  String get moneyFlow => 'Money flow';

  @override
  String get incomeBreakdown => 'Income breakdown';

  @override
  String get accounts2 => 'Accounts';

  @override
  String get customizeInsights => 'Customize insights';

  @override
  String get chooseWhatAppearsOnYourHome =>
      'Choose what appears on your home screen';

  @override
  String get noCategoryYet => 'No category yet';

  @override
  String get noRecentActivity => 'No recent activity';

  @override
  String get setABudget => 'Set a budget';

  @override
  String get tapToGetStarted => 'Tap to get started';

  @override
  String get incomeMinusExpenses => 'Income minus expenses';

  @override
  String get savingsRate2 => 'Savings rate';

  @override
  String get insights2 => 'Insights';

  @override
  String get analytics2 => 'Analytics ›';

  @override
  String get subscriptions2 => 'Subscriptions ›';

  @override
  String get spending => 'SPENDING';

  @override
  String get moneyInOut => 'MONEY IN & OUT';

  @override
  String get plans => 'PLANS';

  @override
  String get wealth => 'WEALTH';

  @override
  String get addWidget => 'Add widget';

  @override
  String get chooseWhatAppearsOnYourHome2 =>
      'Choose what appears on your home screen.';

  @override
  String get allWidgetsAreOnYourHome => 'All widgets are on your home screen';

  @override
  String get spending2 => 'Spending';

  @override
  String get moneyInOut2 => 'Money in & out';

  @override
  String get plans2 => 'Plans';

  @override
  String get topSpendingDailyAverage => 'Top Spending, Daily Average';

  @override
  String get moneyFlowSavingsRate => 'Money Flow, Savings Rate';

  @override
  String get subscriptionsBudget => 'Subscriptions, Budget';

  @override
  String get accountsInvestments => 'Accounts, Investments';

  @override
  String get arrangeSections => 'Arrange sections';

  @override
  String get dragToChangeTheirOrderOn =>
      'Drag to change their order on your home screen.';

  @override
  String get noCategoryData => 'No category data';

  @override
  String get general => 'General';

  @override
  String get topSpending => 'Top Spending';

  @override
  String get nothingDue => 'Nothing due';

  @override
  String get dueToday2 => 'Due today!';

  @override
  String get dueTomorrow2 => 'Due tomorrow';

  @override
  String get noSubscriptionsYet => 'No subscriptions yet';

  @override
  String get setBudget2 => 'Set Budget';

  @override
  String get overLimit2 => 'Over limit';

  @override
  String get tapToSetMonthlyBudget2 => 'Tap to set monthly budget';

  @override
  String get moneyFlow2 => 'Money Flow';

  @override
  String get leftOver => 'Left over';

  @override
  String get deficit2 => 'Deficit';

  @override
  String get accountBalance => 'Account balance';

  @override
  String get v1Account => '1 account';

  @override
  String get dailyAverage2 => 'Daily Average';

  @override
  String get dailyAverage3 => 'Daily Average';

  @override
  String get investments => 'Investments';

  @override
  String get addOne => 'Add one';

  @override
  String get trackYourInvestmentsHere => 'Track your investments here';

  @override
  String get analytics3 => 'Analytics';

  @override
  String get addYourRecurringIncome => 'Add your recurring income';

  @override
  String balanceUpdatedForAccount(String name) {
    return 'Balance updated successfully for \"$name\"';
  }

  @override
  String accountWillBeDeleted(String name) {
    return '$name will be deleted.';
  }

  @override
  String get addNumberFromBankTexts => 'Add a number from your bank\'s texts';

  @override
  String get addAnotherNumber => 'Add another number';

  @override
  String itemWillBeRemovedFromHome(String label) {
    return '\"$label\" will be removed from Home.';
  }

  @override
  String percentUsed(int percent) {
    return '$percent% used';
  }

  @override
  String accountsCountLabel(int count) {
    return '$count accounts';
  }

  @override
  String keptOfTotalIncome(String amount) {
    return 'kept of the $amount';
  }

  @override
  String acrossAccountsCount(int count) {
    return 'across $count accounts';
  }

  @override
  String averageOverDays(int days) {
    return 'Average over $days days';
  }

  @override
  String investmentsCountLabel(int count) {
    return '$count investments';
  }

  @override
  String get stocksCrypto => 'Stocks & Crypto';

  @override
  String get investmentPortfolio => 'Investment Portfolio';

  @override
  String get moneyMarketFund2 => 'Money Market Fund';

  @override
  String get apartment => 'Apartment';

  @override
  String get business2 => 'Business';

  @override
  String get personalAsset2 => 'Personal Asset';

  @override
  String get whatAreYouAdding => 'What are you adding?';

  @override
  String get assetCategory => 'Asset Category';

  @override
  String get annualYield => 'Annual Yield';

  @override
  String get assetValueChange => 'Asset Value Change';

  @override
  String get investmentMarket => 'Investment Market';

  @override
  String get trackingMethod => 'Tracking Method';

  @override
  String get cardSmsNumbers => 'Card SMS Numbers';

  @override
  String get chooseAnAccountTypeToCustomize =>
      'Choose an account type to customize tracking';

  @override
  String get chooseInvestmentOrAssetTypeTo =>
      'Choose investment or asset type to track value and yields';

  @override
  String get estimatedAnnualYieldGuidelineOnly =>
      'Estimated annual yield (guideline only)';

  @override
  String get automaticEstimateOrManualUpdate =>
      'Automatic estimate or manual update';

  @override
  String get chooseMarketOrPlatformManagingYour =>
      'Choose market or platform managing your portfolio';

  @override
  String get howDoesYourBankNotifyYou =>
      'How does your bank notify you of purchases?';

  @override
  String get theNumberThatAppearsInBank =>
      'The number that appears in bank SMS';

  @override
  String get enterAccountDetailsToSaveImmediately =>
      'Enter account details to save immediately';

  @override
  String get pleaseEnterAccountOrWalletName =>
      'Please enter account or wallet name';

  @override
  String get moneyYouCanSpend => 'MONEY YOU CAN SPEND';

  @override
  String get thingsYouOwn => 'THINGS YOU OWN';

  @override
  String get moneyMarketFund3 => 'Money market fund';

  @override
  String get moneyMarketFundWithEstimatedAnnual =>
      'Money market fund with estimated annual yield, top-ups, and withdrawals';

  @override
  String get apartmentOrLand => 'Apartment or land';

  @override
  String get residentialCommercialApartmentOrLand =>
      'Residential, commercial apartment, or land';

  @override
  String get personalVehicleAutomobileOrRide =>
      'Personal vehicle, automobile, or ride';

  @override
  String get business3 => 'Business';

  @override
  String get aStartupCompanyRetailShopOr =>
      'A startup, company, retail shop, or venture';

  @override
  String get stocksAndCrypto => 'Stocks and crypto';

  @override
  String get stockMarketPortfoliosAndDigitalAssets =>
      'Stock market portfolios and digital assets';

  @override
  String get somethingElseYouOwn => 'Something else you own';

  @override
  String get valuablesCollectiblesArtOrOtherAssets =>
      'Valuables, collectibles, art, or other assets';

  @override
  String get egyptianStocksEgx => 'Egyptian Stocks (EGX)';

  @override
  String get thndrEfgHermesMubasherOstoul =>
      'Thndr, EFG Hermes, Mubasher, Ostoul';

  @override
  String get usGlobalStocks => 'US & Global Stocks';

  @override
  String get interactiveBrokersBarakaTrading212 =>
      'Interactive Brokers, Baraka, Trading212';

  @override
  String get cryptocurrency => 'Cryptocurrency';

  @override
  String get binanceBybitColdWalletMetamask =>
      'Binance, Bybit, Cold Wallet, Metamask';

  @override
  String get otherPortfolio => 'Other Portfolio';

  @override
  String get managedFundsDiverseInvestmentPortfolio =>
      'Managed funds, diverse investment portfolio';

  @override
  String get whatDoesItPayAYear => 'What does it pay a year?';

  @override
  String get theYearlyRateAnnouncedByThe =>
      'The yearly rate announced by the fund (an estimate only; no automatic daily yield is added. Valuation is updated manually based on statements).';

  @override
  String get aYear => '% a year';

  @override
  String get doesItsValueChangeOnIts => 'Does its value change on its own?';

  @override
  String get thePrimaryAndReliableModeFor =>
      'The primary and reliable mode for asset valuation is manual updating. Automatic annual estimates are purely illustrative and not actual market prices.';

  @override
  String get noILlUpdateItMyself => 'No, I\'ll update it myself';

  @override
  String get mahfaztiRemindsYouToUpdateIt =>
      'Mahfazti reminds you to update it';

  @override
  String get yesAbout => 'Yes, about';

  @override
  String get v3Months => '3 months';

  @override
  String get v6Months => '6 months';

  @override
  String get never => 'Never';

  @override
  String get up => 'Up';

  @override
  String get down => 'Down';

  @override
  String get every3Months => 'Every 3 months';

  @override
  String get every6Months => 'Every 6 months';

  @override
  String get egxStocks => 'EGX Stocks';

  @override
  String get usStocks => 'US Stocks';

  @override
  String get crypto => 'Crypto';

  @override
  String get portfolio => 'Portfolio';

  @override
  String get chooseHowYourBankAlertsYou =>
      'Choose how your bank alerts you so we can track transactions accurately';

  @override
  String get smsMessages => 'SMS Messages';

  @override
  String get popular => 'Popular';

  @override
  String get textMessagesReceivedFromYourBank =>
      'Text messages received from your bank upon card purchases';

  @override
  String get appPushNotification => 'App Push Notification';

  @override
  String get pushNotificationsFromYourMobileBanking =>
      'Push notifications from your mobile banking or wallet app';

  @override
  String get numberFromBankSms => 'Number from bank SMS';

  @override
  String get enterTheLast4DigitsOf =>
      'Enter the last 4 digits of your card or identifier shown in bank SMS. You can add multiple cards.';

  @override
  String get last4DigitsEG8920 => 'Last 4 digits (e.g. 8920)';

  @override
  String get notSureSeeBankSmsExamples => 'Not sure? See bank SMS examples';

  @override
  String get cibSmsExample =>
      'Purchase of EGP 350.00 with your card ending **8920 at Spinneys. Available balance...';

  @override
  String get nbeSmsExample =>
      'EGP 120.00 debited from purchase card ****4311 on 23/10/2026...';

  @override
  String get banqueMisrSmsExample =>
      'EGP 500.00 debit completed with card ending **7721...';

  @override
  String get nbe => 'NBE';

  @override
  String get skipForNow => 'Skip for now';

  @override
  String get number => 'Number:';

  @override
  String get accountOrWalletName => 'Account or Wallet Name';

  @override
  String get creditLimit => 'Credit Limit';

  @override
  String get eG50000 => 'e.g. 50,000';

  @override
  String get totalCreditLimitAssignedToThis =>
      'Total credit limit assigned to this card by the bank.';

  @override
  String get billingDay => 'Billing Day';

  @override
  String get eG25 => 'e.g. 25';

  @override
  String get monthlyDateWhenYourStatementCloses =>
      'Monthly date when your statement closes and charges are calculated.';

  @override
  String get dueDay => 'Due Day';

  @override
  String get eG15 => 'e.g. 15';

  @override
  String get monthlyDeadlineToPayBalanceAnd =>
      'Monthly deadline to pay balance and avoid interest or late fees.';

  @override
  String get minPayment => 'Min Payment %';

  @override
  String get optional => '(Optional)';

  @override
  String get eG5 => 'e.g. 5';

  @override
  String get minimumPercentageRequiredByTheBank =>
      'Minimum percentage required by the bank monthly (typically 5%).';

  @override
  String get currentAvailableBalance => 'Current Available Balance';

  @override
  String get actualRemainingBalanceAvailableToSpend =>
      'Actual remaining balance available to spend right now.';

  @override
  String get totalAmountInvested => 'Total Amount Invested';

  @override
  String get totalPrincipalInvestedOrDepositedUsed =>
      'Total principal invested or deposited, used to track profit/loss percentage.';

  @override
  String get howOftenDoYouWantTo => 'How often do you want to update it?';

  @override
  String get noteOptional3 => 'Note (optional)';

  @override
  String get eGContractIdPropertyLocation =>
      'e.g. Contract ID, property location, details...';

  @override
  String get autoSelectedIcon => 'Auto-selected icon';

  @override
  String get tapToChangeIcon => 'Tap to change icon';

  @override
  String get bankOrApp2 => 'Bank or App';

  @override
  String get selectBankOrIssuer => 'Select Bank or Issuer';

  @override
  String get tapToChange => 'Tap to change';

  @override
  String get eGCibNbeBanqueMisr => 'e.g. CIB, NBE, Banque Misr';

  @override
  String get eG50 => 'e.g. 50';

  @override
  String get g2 => 'g';

  @override
  String get enterTotalWeightInGramsTo =>
      'Enter total weight in grams to calculate estimated value accurately.';

  @override
  String get totalPurchasePrice => 'Total Purchase Price';

  @override
  String get enterWhatYouPaidOnThat => 'Enter what you paid on that date';

  @override
  String get totalForEnteredWeight => 'Total for entered weight';

  @override
  String get totalPaidForTheEnteredWeight =>
      'Total paid for the entered weight. The per-gram cost is calculated automatically.';

  @override
  String get accountSettings => 'Account settings';

  @override
  String get paidFrom => 'Paid from';

  @override
  String get notFromAnAccountDefault => 'Not from an account (Default)';

  @override
  String get purchaseCostWillBeDeductedFrom =>
      'Purchase cost will be deducted from this account';

  @override
  String get quantityAddedWithoutChangingAnyCash =>
      'Quantity added without changing any cash balance';

  @override
  String get defaultIsExternalPurchaseNotTouching =>
      'Default is external purchase not touching accounts, or link to an account to deduct cost as an asset purchase.';

  @override
  String get chooseTheAccountYouPaidFrom =>
      'Choose the account you paid from. This won’t count as spending.';

  @override
  String get notFromAnAccount => 'Not from an account';

  @override
  String get aGiftOrGoldYouAlready => 'A gift, or gold you already had';

  @override
  String get karatPurity2 => 'Karat / Purity';

  @override
  String get k => 'k';

  @override
  String get pure => 'Pure';

  @override
  String get sterling => 'Sterling';

  @override
  String get coins => 'Coins';

  @override
  String get common => 'Common';

  @override
  String get purchaseDate => 'Purchase date';

  @override
  String get purchaseDate2 => 'Purchase Date';

  @override
  String get tapToSelectPurchaseDate => 'Tap to select purchase date';

  @override
  String get yourPurchaseDateWillBeMarked =>
      'Your purchase date will be marked on the chart to track performance since that day.';

  @override
  String get autoUpdateMarketPrice => 'Auto-update Market Price';

  @override
  String get keepTheValueInSyncWith =>
      'Keep the value in sync with market prices';

  @override
  String get currentValue2 => 'Current value';

  @override
  String get updatingPrice => 'Updating price';

  @override
  String get liveMarketPrice => 'Live market price';

  @override
  String get lastSavedPrice => 'Last saved price';

  @override
  String get atPurchaseCost => 'At purchase cost';

  @override
  String get calculatedFromActualPurchasePriceMarket =>
      'Calculated from actual purchase price — market valuation not yet fetched';

  @override
  String get marketValuationUnavailableEnterPurchasePrice =>
      'Market valuation unavailable — enter purchase price above';

  @override
  String get enterWeightInGramsToCalculate =>
      'Enter weight in grams to calculate value';

  @override
  String get totalPurchaseCost => 'Total Purchase Cost';

  @override
  String get additionalOptions => 'Additional Options';

  @override
  String get excludeFromNetWorth => 'Exclude from Net Worth';

  @override
  String get excludeFromTotalBalance => 'Exclude from Total Balance';

  @override
  String get balanceWonTCountTowardYour =>
      'Balance won\'t count toward your net worth on the home screen';

  @override
  String get balanceTransactionsWonTCountToward =>
      'Balance & transactions won\'t count toward your net worth';

  @override
  String get autoAddInstapayTransferFee => 'Auto-add InstaPay transfer fee';

  @override
  String get instapayDeductsA01Fee =>
      'InstaPay deducts a 0.1% fee (max 20 EGP).\n• If your bank includes this fee in the SMS amount, turn this off.\n• If your bank only shows the base transfer amount, leave this on so we auto-add the fee to match your actual deduction.';

  @override
  String get depositAtmWithdrawalsHere => 'Deposit ATM Withdrawals Here';

  @override
  String get cashWithdrawalsFromBankWillAuto =>
      'Cash withdrawals from bank will auto-transfer here to prevent double spending';

  @override
  String get thisWeek => 'This Week';

  @override
  String get allAccounts2 => 'All Accounts';

  @override
  String get banqueMisr2 => 'Banque Misr';

  @override
  String get cashWallet2 => 'Cash Wallet';

  @override
  String get vodafoneCash2 => 'Vodafone Cash';

  @override
  String get cashWallet3 => 'Cash Wallet';

  @override
  String get lastMonth2 => 'Last Month';

  @override
  String get spent2 => 'Spent';

  @override
  String get received => 'Received';

  @override
  String get newestFirst => 'Newest First';

  @override
  String get oldestFirst => 'Oldest First';

  @override
  String get highestAmount => 'Highest Amount';

  @override
  String get refresh => 'Refresh';

  @override
  String get filterByDate => 'Filter by date';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get lastWeek => 'Last Week';

  @override
  String get earlierThisMonth => 'Earlier This Month';

  @override
  String get copyAmount => 'Copy Amount';

  @override
  String get searchResults => 'Search Results';

  @override
  String get mostPopular2 => 'Most Popular';

  @override
  String get egyptianBanks => 'Egyptian Banks';

  @override
  String get fintechDigitalWallets => 'Fintech & Digital Wallets';

  @override
  String get banksAroundTheWorld => 'Banks Around the World';

  @override
  String get localEgyptianBanks => 'Local Egyptian Banks';

  @override
  String get selectBankOrApp => 'Select Bank or App';

  @override
  String get popular2 => 'Popular';

  @override
  String get localBanks => 'Local Banks';

  @override
  String get fintech => 'Fintech';

  @override
  String get worldBanks => 'World Banks';

  @override
  String get searchByBankOrAppName => 'Search by bank or app name...';

  @override
  String get trySearchingWithBankOrApp =>
      'Try searching with bank or app name in Arabic or English';

  @override
  String get selectCurrency3 => 'Select Currency';

  @override
  String get searchByNameCodeOrSymbol =>
      'Search by name, code, or symbol (e.g. EGP, USD)...';

  @override
  String get noMatchingCurrenciesFound => 'No matching currencies found';

  @override
  String get trySearchingWithAnotherCodeOr =>
      'Try searching with another code or name';

  @override
  String get clearSearch2 => 'Clear Search';

  @override
  String portfolioPnlLabel(String label) {
    return '$label · Portfolio P&L';
  }

  @override
  String mmfYieldPerYear(String rate) {
    return 'Money Market Fund · $rate% a year yield';
  }

  @override
  String autoEstimatePerYear(String rate) {
    return 'Auto-estimate: $rate% a year';
  }

  @override
  String manualUpdateReminder(String period) {
    return 'Manual update · Reminder: $period';
  }

  @override
  String certificateNamed(String name) {
    return '$name Certificate';
  }

  @override
  String karatLabel(String karat) {
    return '$karat Karat';
  }

  @override
  String silverKaratLabel(String karat) {
    return 'Silver $karat';
  }

  @override
  String noResultsForQuery(String query) {
    return 'No results for \"$query\"';
  }

  @override
  String get allAccounts3 => 'All Accounts';

  @override
  String get mainAccount => 'Main Account';

  @override
  String get egp => 'EGP';

  @override
  String get moneyFlow3 => 'Money Flow';

  @override
  String get income4 => 'Income';

  @override
  String get netCashflow => 'Net cashflow';

  @override
  String get positive => 'Positive';

  @override
  String get negative => 'Negative';

  @override
  String get savingsRate3 => 'Savings rate';

  @override
  String get ofWhatYouEarned => 'of what you earned';

  @override
  String get whereItGoes => 'Where it goes';

  @override
  String get noExpensesRecordedForThisPeriod =>
      'No expenses recorded for this period';

  @override
  String get groups => 'Groups';

  @override
  String get ungrouped => 'Ungrouped';

  @override
  String get noMonthlyBudgetSet => 'No Monthly Budget Set';

  @override
  String get setAMonthlySpendingLimitTo =>
      'Set a monthly spending limit to control your cash flow';

  @override
  String get setMonthlyBudget2 => 'Set Monthly Budget';

  @override
  String get selectMonth2 => 'Select Month';

  @override
  String get enterYourTargetMonthlySpendingLimit =>
      'Enter your target monthly spending limit:';

  @override
  String get amountEG25000 => 'Amount (e.g. 25000)';

  @override
  String get remove2 => 'Remove';

  @override
  String get budgetRemoved => 'Budget removed';

  @override
  String get monthlyBudgetUpdatedSuccessfully =>
      'Monthly budget updated successfully';

  @override
  String get enterYourTargetMonthlySpendingLimit2 =>
      'Enter your target monthly spending limit:';

  @override
  String get remove3 => 'Remove';

  @override
  String get netWorth => 'Net worth';

  @override
  String get assets => 'Assets';

  @override
  String get debt => 'Debt';

  @override
  String get historicalChartPoint => 'Historical chart point';

  @override
  String get totalNetWorth => 'Total Net Worth';

  @override
  String get totalOwnedAssets => 'Total owned assets';

  @override
  String get totalOutstandingDebt => 'Total outstanding debt';

  @override
  String get thisMonth2 => 'this month';

  @override
  String get debtFree => 'Debt-free';

  @override
  String get safe => 'Safe';

  @override
  String get fair => 'Fair';

  @override
  String get low => 'Low';

  @override
  String get financialRunway => 'Financial Runway';

  @override
  String get assetAllocation => 'Asset Allocation';

  @override
  String get cashBank => 'Cash & Bank';

  @override
  String get goldMetals => 'Gold & Metals';

  @override
  String get cdsYield => 'CDs & Yield';

  @override
  String get properties => 'Properties';

  @override
  String get estimatedPassiveIncome => 'Estimated Passive Income';

  @override
  String get growYourAssetYield => 'Grow Your Asset Yield';

  @override
  String get estimatedMonthlyCashPayoutFromBank =>
      'Estimated monthly cash payout from bank certificates';

  @override
  String get addCdsFundsOrGoldTo =>
      'Add CDs, funds, or gold to track effortless monthly yield';

  @override
  String get mo => 'mo';

  @override
  String get inflationHedgeGold => 'Inflation hedge (Gold): ';

  @override
  String get debtToAssetHealth => 'Debt-to-Asset Health';

  @override
  String get zeroOutstandingLiabilities100DebtFree =>
      'Zero outstanding liabilities — 100% debt-free';

  @override
  String get nothingYouOwnIsHereYet => 'Nothing you own is here yet';

  @override
  String get anApartmentACarAFund =>
      'An apartment, a car, a fund, gold or a certificate. Add it once and it counts toward your net worth, with your bank accounts.';

  @override
  String get addSomethingYouOwn => 'Add something you own';

  @override
  String get includedAssets => 'Included Assets';

  @override
  String get add2 => '+ Add';

  @override
  String get noDebtOrLiabilitiesRecorded => 'No debt or liabilities recorded';

  @override
  String get youAreCurrentlyDebtFree => 'You are currently debt-free.';

  @override
  String get addCreditCardOrLiability => 'Add credit card or liability';

  @override
  String get debtLiabilities => 'Debt & Liabilities';

  @override
  String get availableNow => 'available now';

  @override
  String get spendable => 'SPENDABLE';

  @override
  String get addAccountOrWallet => 'Add account or wallet';

  @override
  String get spendingBreakdown => 'Spending Breakdown';

  @override
  String get allAccounts4 => 'All accounts';

  @override
  String get totalSpent => 'Total spent';

  @override
  String get newGroup => 'New Group';

  @override
  String get createAGroupToOrganizeMultiple =>
      'Create a group to organize multiple categories together';

  @override
  String get groupCreatedSuccessfully => 'Group created successfully';

  @override
  String get groupUpdatedSuccessfully => 'Group updated successfully';

  @override
  String get deleteGroup => 'Delete Group';

  @override
  String get groupDeleted => 'Group deleted';

  @override
  String get editGroup => 'Edit Group';

  @override
  String get groupsCategories => 'Groups & Categories';

  @override
  String get categories2 => 'categories';

  @override
  String get noCategoriesInThisGroupYet => 'No categories in this group yet';

  @override
  String get ungrouped2 => 'Ungrouped';

  @override
  String get chooseAnActionForThisGroup => 'Choose an action for this group';

  @override
  String get categoryUpdatedSuccessfully => 'Category updated successfully';

  @override
  String get categoryDeletedSuccessfully => 'Category deleted successfully';

  @override
  String get deleteCategory2 => 'Delete Category';

  @override
  String get unused => 'Unused';

  @override
  String get noBudget => 'No budget';

  @override
  String get overBudget2 => 'Over budget';

  @override
  String get categoryIcon => 'Category Icon';

  @override
  String get editCategory => 'Edit Category';

  @override
  String get categoryName2 => 'Category Name';

  @override
  String get eGShoppingTransport => 'e.g. Shopping, Transport...';

  @override
  String get group => 'Group';

  @override
  String get noGroup => 'No group';

  @override
  String get groupIcon => 'Group Icon';

  @override
  String get groupName => 'Group Name';

  @override
  String get eGDailyEssentialsFixedBills =>
      'e.g. Daily Essentials, Fixed Bills...';

  @override
  String get groupColor => 'Group Color';

  @override
  String get aGroupHoldsCategoriesTogetherOn =>
      'A group holds categories together. On the budgets screen, it shows the total of everything to give you a clear overview.';

  @override
  String get finance => 'Finance';

  @override
  String get food => 'Food';

  @override
  String get transport => 'Transport';

  @override
  String get homeBills => 'Home & Bills';

  @override
  String get shopping => 'Shopping';

  @override
  String get healthGym => 'Health & Gym';

  @override
  String get entertainment => 'Entertainment';

  @override
  String get educationWork => 'Education & Work';

  @override
  String get familyLife => 'Family & Life';

  @override
  String get other => 'Other';

  @override
  String get accountIcon2 => 'Account Icon';

  @override
  String get searchIcons => 'Search icons...';

  @override
  String get showAll => 'Show All';

  @override
  String get noMatchingIcons => 'No matching icons';

  @override
  String get showAllIcons => 'Show all icons';

  @override
  String get heyThere => 'Hey there 👋';

  @override
  String get iMMahfaztiYourMoneyCopilot =>
      'I\'m Mahfazti — your money copilot. I can dig into your spending, compare months and help you plan ahead.';

  @override
  String get messages => 'messages';

  @override
  String get recent => 'RECENT';

  @override
  String get seeAll3 => 'See all';

  @override
  String get askMeAnything => 'Ask me anything...';

  @override
  String get askMeAnythingAboutYourMoney =>
      'Ask me anything about your money — I know your transactions, accounts, and budgets.';

  @override
  String get tryNext => 'Try next:';

  @override
  String get helpful => 'Helpful?';

  @override
  String get sayAnything => 'Say anything...';

  @override
  String get history => 'History';

  @override
  String get noSavedConversationsYet => 'No saved conversations yet.';

  @override
  String get anyConversationYouStartWithThe =>
      'Any conversation you start with the assistant will appear here so you can revisit it anytime.';

  @override
  String get today2 => 'TODAY';

  @override
  String get earlier => 'EARLIER';

  @override
  String get holdAConversationToDeleteIt => 'Hold a conversation to delete it.';

  @override
  String get nameYourAssistant => 'Name your assistant';

  @override
  String get callItWhateverYouWantIt =>
      'Call it whatever you want, it will answer to it.';

  @override
  String get leaveItEmptyToGoBack =>
      'Leave it empty to go back to Mahfazti AI.';

  @override
  String get ask => 'Ask';

  @override
  String get selectWallet => 'Select wallet';

  @override
  String get pleaseSelectFinancialWalletFirst =>
      'Please select a financial wallet first';

  @override
  String get pleaseEnterValidConvertedAmount =>
      'Please enter a valid converted amount';

  @override
  String get assetLabel => 'Asset';

  @override
  String get selectedWallet => 'Selected wallet';

  @override
  String get financialWalletRequired => 'Financial wallet required';

  @override
  String youWillReceiveInCurrency(String currency) {
    return 'You\'ll receive ($currency)';
  }

  @override
  String equivalentInCurrency(String currency) {
    return 'Equivalent ($currency)';
  }

  @override
  String get useMarketRate => 'Use market rate';

  @override
  String get fetchingRate => 'Fetching rate...';

  @override
  String get fetchingExchangeRate => 'Fetching exchange rate...';

  @override
  String get enterAmountPrompt => 'Enter amount';

  @override
  String get rateCustom => 'custom';

  @override
  String get rateMarket => 'market';

  @override
  String get rateUnavailableEnterAmount =>
      'Rate unavailable — enter the amount yourself';

  @override
  String get recordValue => 'Record value';

  @override
  String get worthNowInMahfazti => 'Worth now in Mahfazti';

  @override
  String get whatIsItWorthNow => 'What is it worth now?';

  @override
  String get mahfaztiRecordsDifferenceGainLoss =>
      'Mahfazti records the difference as a gain or a loss, so the return stays right.';

  @override
  String get enterNewValueToCalculateGainLoss =>
      'Enter the new value to calculate gain or loss';

  @override
  String get noChangeFromCurrentValue => 'No change from current value';

  @override
  String recordedAsGainOf(String amount, String currency) {
    return 'Recorded as a gain of $amount $currency';
  }

  @override
  String recordedAsLossOf(String amount, String currency) {
    return 'Recorded as a loss of $amount $currency';
  }

  @override
  String shortGainValue(String amount, String currency) {
    return 'Gain +$amount $currency';
  }

  @override
  String shortLossValue(String amount, String currency) {
    return 'Loss -$amount $currency';
  }

  @override
  String get enterNewValueShort => 'Enter new value';

  @override
  String get sameAsCurrentShort => 'Same as current';

  @override
  String get differenceRecordedShort =>
      'Difference is recorded as gain or loss';

  @override
  String get enterValueToday => 'Enter the value you would use today.';

  @override
  String get changeFromCurrentValue => 'CHANGE FROM CURRENT VALUE';

  @override
  String asOfDate(String date) {
    return 'As of $date';
  }

  @override
  String get updatesAssetNotCashBalance =>
      'Updates this asset, not your cash balance';

  @override
  String get valueGain => 'Value gain';

  @override
  String get valueLoss => 'Value loss';

  @override
  String get unchangedValuation => 'No value change';

  @override
  String get recordedValue => 'Recorded value';

  @override
  String get suggestionFuel => 'Fuel';

  @override
  String get suggestionMaintenance => 'Maintenance';

  @override
  String get suggestionCarWash => 'Car wash';

  @override
  String get suggestionInsurance => 'Insurance';

  @override
  String get suggestionParking => 'Parking & Tolls';

  @override
  String get suggestionRideShare => 'Ride-share';

  @override
  String get suggestionMonthlyRent => 'Monthly rent';

  @override
  String get suggestionUtilities => 'Utilities';

  @override
  String get suggestionSupplies => 'Supplies';

  @override
  String get suggestionSales => 'Sales';

  @override
  String get arrangeAccounts => 'Arrange accounts';

  @override
  String get insufficientBalanceTitle => 'Insufficient balance';

  @override
  String insufficientBalanceMessage(
    String account,
    String balance,
    String amount,
  ) {
    return 'Your $account balance is $balance, which is less than $amount. Would you like to set its balance?';
  }

  @override
  String get setBalance => 'Set balance';

  @override
  String get enterCurrentWalletBalance =>
      'Enter the actual balance in this account.';

  @override
  String get howMuchDidYouSellItFor => 'How much did you sell it for?';

  @override
  String get enterFinalSalePriceToTransfer =>
      'Enter the final sale price to transfer proceeds.';

  @override
  String get netProfitLoss => 'NET PROFIT / LOSS';

  @override
  String get depositProceedsTo => 'Deposit proceeds to';

  @override
  String get transfersSaleProceedsToWallet =>
      'Transfers sale proceeds to the selected wallet';

  @override
  String get confirmSellTitle => 'Confirm Asset Sale';

  @override
  String confirmSellMessage(
    String asset,
    String salePrice,
    String proceeds,
    String wallet,
  ) {
    return 'Sell $asset for $salePrice and deposit $proceeds into $wallet?';
  }

  @override
  String get sellAction => 'Sell';

  @override
  String get amountEnteringWallet => 'Amount entering wallet';

  @override
  String get costBasisUnavailableNotice =>
      'Purchase price / cost basis not recorded — realized profit/loss unavailable.';

  @override
  String get pleaseSelectReceivingWallet =>
      'Please select a receiving financial wallet.';

  @override
  String transferNamedValueToDefaultWallet(String value, String wallet) {
    return 'Transfer $value to $wallet then delete';
  }

  @override
  String get goneDeleteOnly => 'Gone, delete only';

  @override
  String get cannotTransferZeroValue =>
      'Asset current value is zero. Choose \'Gone, delete only\' to remove it.';

  @override
  String get noEligibleDefaultWallet =>
      'No eligible default financial wallet found. Please set a main wallet or sell the asset manually.';

  @override
  String get activeAccountsTab => 'Active';

  @override
  String get archivedAccountsTab => 'Archived';

  @override
  String get statusSold => 'Sold';

  @override
  String get statusRemoved => 'Removed';

  @override
  String soldOnDate(String date) {
    return 'Sold on $date';
  }

  @override
  String removedOnDate(String date) {
    return 'Removed on $date';
  }

  @override
  String get realizedProfitLoss => 'Realized profit / loss';

  @override
  String get proceedsReceived => 'Proceeds received';

  @override
  String get salePriceLabel => 'Sale price';

  @override
  String get noArchivedAccounts => 'No archived accounts yet';

  @override
  String get archivedReadOnlyNotice => 'Archived asset — read-only history';

  @override
  String get viewAssetDetailsLabel => 'View asset details';

  @override
  String exchangeRateUnavailableForConversion(String from, String to) {
    return 'Exchange rate unavailable between $from and $to. Use \'Sell asset\' to enter proceeds or rate.';
  }

  @override
  String confirmUndoAssetSaleTransaction(String title) {
    return 'Deleting \"$title\" will undo the asset sale, deduct the saved proceeds from your wallet, and restore the asset to active.';
  }

  @override
  String deleteAlertFxPreview(
    String assetValue,
    String rate,
    String proceeds,
    String wallet,
  ) {
    return 'Asset value: $assetValue\nExchange rate: $rate\nWill enter $wallet: $proceeds';
  }

  @override
  String get howMuchDidYouPayLabel => 'How much did you pay?';

  @override
  String get requiredForWalletPayment => 'Required';

  @override
  String get leaveBlankIfUnknownPurchaseCost =>
      'Leave blank if unknown — it won\'t be inferred from current value.';

  @override
  String willDeductAmountFromWallet(String amount, String wallet) {
    return 'Will deduct $amount from $wallet';
  }

  @override
  String get pleaseEnterPaidPurchaseAmount =>
      'Please enter the actual amount paid from the selected wallet.';

  @override
  String get spendableLabel => 'Spendable';

  @override
  String get investedLabel => 'Invested';

  @override
  String get viewAllAccounts => 'View all accounts';

  @override
  String get addAccountLower => 'Add account';

  @override
  String get sourceInsufficientForAdjustment =>
      'The source account does not have enough balance.';

  @override
  String get sourceOutsideAccounts => 'Source: outside your accounts';

  @override
  String get outsideYourAccounts => 'Outside your accounts';

  @override
  String get unknownLabel => 'Unknown';

  @override
  String offlineLastUpdated(String time) {
    return 'Offline · Last updated: $time';
  }

  @override
  String get partialDataLabel => 'Partial data';

  @override
  String partialDataWithCurrencies(String currencies) {
    return 'Partial data ($currencies)';
  }

  @override
  String get otherAccounts => 'Other accounts';

  @override
  String get allTimeLabel => 'All time';

  @override
  String get allAccountsLabel => 'All Accounts';

  @override
  String get selectedAccountLabel => 'Selected Account';

  @override
  String get categoryFilterLabel => 'Category filter';

  @override
  String get balanceAdjustmentTitle => 'Balance Adjustment';

  @override
  String get balanceAdjustmentCategory => 'Balance adjustment';

  @override
  String get initialBalanceTitle => 'Initial Balance';

  @override
  String get offlineCannotModifyTransactions =>
      'Cannot edit or delete transactions while offline.';

  @override
  String get deleteAdjustmentWithSourceConfirm =>
      'Deleting this entry removes the amount from the new account and returns it to the source account. Continue?';

  @override
  String get deleteAdjustmentConfirm =>
      'Deleting this entry reverses its effect on the account balance. Continue?';

  @override
  String get feeLabel => 'Fee';

  @override
  String get howItsDoing => 'How it\'s doing';

  @override
  String get couldNotLoadAssetPerformance => 'Could not load asset performance';

  @override
  String get noValuationYet => 'No valuation yet';

  @override
  String get currentValueLabel => 'Current value';

  @override
  String get assetReturnLabel => 'Asset return';

  @override
  String get netAssetReturnLabel => 'Net asset return';

  @override
  String fromInvestedBasis(String amount) {
    return 'From $amount invested';
  }

  @override
  String get marketChangeLabel => 'Market change';

  @override
  String vsInvestedCapitalPct(String pct) {
    return 'vs invested capital ($pct)';
  }

  @override
  String get netOperatingLabel => 'Net operating';

  @override
  String lastValuationPrefix(String date) {
    return 'Last valuation: $date';
  }

  @override
  String get estimatedAnnualYield => 'Estimated annual yield';

  @override
  String get estimatedYieldNotSet => 'Estimated yield not set';

  @override
  String get inOutHiddenMask => 'In ••• · Out •••';

  @override
  String get noUpdatedAssetValueYet =>
      'No updated value recorded for this asset yet';

  @override
  String get periodUpper => 'PERIOD';

  @override
  String get availableCreditUpper => 'AVAILABLE CREDIT';

  @override
  String get youOweUpper => 'YOU OWE';

  @override
  String get youOwePrefix => 'You owe: ';

  @override
  String get capitalLabel => 'Capital';

  @override
  String get cardDetailsAndBills => 'Card details & bills';

  @override
  String get availableCreditLabel => 'Available credit';

  @override
  String get maturedActionNeeded => 'Matured — Action needed';

  @override
  String get incompleteValuationLabel => '-- · Incomplete';

  @override
  String get categoryChangesTitle => 'Category changes';

  @override
  String get paydayTitle => 'Payday';

  @override
  String get touchAndHoldToRemoveWidget =>
      'Touch and hold a widget on your wallet to remove it.';

  @override
  String get dragAccountsToReorder =>
      'Drag accounts up or down to customize their order on Home.';

  @override
  String get noActiveAccounts => 'No active accounts';

  @override
  String get notYetLabel => 'Not yet';

  @override
  String get wasUpper => 'WAS';

  @override
  String get nowUpper => 'NOW';

  @override
  String get needsLastPeriodToCompare => 'Needs last period to compare with';

  @override
  String get moreThanLastMonth => 'more than last month';

  @override
  String get lessThanLastMonth => 'less than last month';

  @override
  String get paydayToday => 'Payday today';

  @override
  String get paydayTomorrow => 'Payday tomorrow';

  @override
  String get addIncomeShort => 'Add income';

  @override
  String get addSalaryPrompt =>
      'Add your salary and anything else that arri...';

  @override
  String get goalsTitle => 'Goals';

  @override
  String get startOneLabel => 'Start one';

  @override
  String get creditLimitLabel => 'Credit Limit';

  @override
  String get fundingSourceLabel => 'Funding source';

  @override
  String get trackAnInstallment => 'Track an installment';

  @override
  String get updateAvailableCreditLabel => 'Update available credit';

  @override
  String get paymentDueLabel => 'Payment due';

  @override
  String get billDayLabel => 'Bill day';

  @override
  String get minimumPaymentPct => 'Minimum payment (%)';

  @override
  String get noAccountLabel => 'None';

  @override
  String get topUpLabel => 'Top up';

  @override
  String get withdrawCapitalShort => 'Withdraw';

  @override
  String get adjustmentFixedNotice =>
      'Adjustment amounts are fixed. Delete and readjust to change the amount.';

  @override
  String get recoverableCapital => 'Recoverable capital';

  @override
  String get paidFromLabel => 'Paid from';

  @override
  String get dayLabel => 'Day';

  @override
  String get creditLimitUpper => 'CREDIT LIMIT';

  @override
  String get owedLabel => 'Owed';

  @override
  String get paymentDueUpper => 'PAYMENT DUE';

  @override
  String get billDayUpper => 'BILL DAY';

  @override
  String get paidFromUpper => 'PAID FROM';

  @override
  String get availableCreditRightNowUpper => 'AVAILABLE CREDIT RIGHT NOW';

  @override
  String get youOweLabel => 'You owe';

  @override
  String get cannotDeleteAccountOffline =>
      'Cannot delete account while offline.';

  @override
  String get cannotEditAccountOffline => 'Cannot edit account while offline.';

  @override
  String get cannotUpdateCreditOffline =>
      'Cannot update available credit while offline.';

  @override
  String get availableCreditExceedsLimit =>
      'Available credit cannot exceed your credit limit';

  @override
  String get enterValidCreditLimit =>
      'Enter a valid credit limit greater than 0';

  @override
  String get enterValidDayRange => 'Enter a valid day between 1 and 31';

  @override
  String get enterValidPercentageRange =>
      'Enter a valid percentage between 0 and 100';

  @override
  String get chooseSourceAndDestAccount =>
      'Choose a source and destination account.';

  @override
  String get convertToCreditCardTitle => 'Convert to Credit Card';

  @override
  String get currentlySelectedLabel => 'Currently selected';

  @override
  String get noMatchingAccounts => 'No matching accounts';

  @override
  String get noSavedCategoriesOffline =>
      'No saved categories available offline';

  @override
  String get searchByNameOrCurrency => 'Search by name or currency...';

  @override
  String get usualPaymentAccountHint =>
      'The account you usually pay this card from';

  @override
  String get transactionsRemainUnchanged => 'Transactions remain unchanged';

  @override
  String get uncategorizedUpper => 'UNCATEGORIZED';

  @override
  String get enterACertificatePrincipalGreater =>
      'Enter a certificate principal greater than zero.';

  @override
  String get enterAValidAnnualYield =>
      'Enter a valid annual yield rate between 0 and 100%.';

  @override
  String get selectALiquidFinancialAccount =>
      'Select a liquid financial account to receive payouts.';

  @override
  String get selectTheSourceAccountTo =>
      'Select the source account to fund this certificate.';

  @override
  String get exchangeRateIsUnavailableEnter =>
      'Exchange rate is unavailable. Enter a valid exchange rate.';

  @override
  String get sourceMaturedCertificateDoesNot =>
      'Source matured certificate does not have enough principal balance.';

  @override
  String get creditLimitCannotBeNegative => 'Credit limit cannot be negative.';

  @override
  String get availableCreditCannotBeNegative =>
      'Available credit cannot be negative.';

  @override
  String get pleaseEnterTheCreditLimit =>
      'Please enter the credit limit first.';

  @override
  String get availableCreditCannotExceedThe =>
      'Available credit cannot exceed the credit limit.';

  @override
  String get chooseASourceAccountIn =>
      'Choose a source account in the same currency.';

  @override
  String get theSourceAccountDoesNot =>
      'The source account does not have enough balance.';

  @override
  String get enterAValidTargetSavings =>
      'Enter a valid target savings goal greater than zero.';

  @override
  String get enterAValidAnnualYield2 =>
      'Enter a valid annual yield rate between 0 and 100';

  @override
  String get thisRateIsAnEstimated =>
      'This rate is an estimated yield for display only—it does not create income or increase your balance automatically.';

  @override
  String get noteTheEstimatedFigureRecalculates =>
      'Note: The estimated figure recalculates over time and is shown separately—it never changes your recorded account value or net worth automatically. Actual updates happen via \"Record value\" or a capital movement.';

  @override
  String get moneyMarketFundEstYield =>
      'Money Market Fund · Est. yield not set';

  @override
  String get startingBalanceSourceOptional =>
      'Starting balance source (optional)';

  @override
  String get balanceFromOutsideYourAccounts =>
      'Balance from outside your accounts';

  @override
  String get targetDateOptional => 'Target date (optional)';

  @override
  String get principalAmount => 'Principal amount';

  @override
  String get annualYieldRate => 'Annual yield rate (%)';

  @override
  String get startDate => 'Start date';

  @override
  String get firstPayoutDate => 'First payout date';

  @override
  String get setAnEndDate => 'Set an end date';

  @override
  String get maturityEndDate => 'Maturity / end date';

  @override
  String get payoutFrequency => 'Payout frequency';

  @override
  String get autoAddIncomeOnSchedule => 'Auto-add income on schedule';

  @override
  String get addsYieldToTheDeposit =>
      'Adds yield to the deposit account on each due date.';

  @override
  String get depositAccountForPayouts => 'Deposit account for payouts';

  @override
  String get required => 'Required';

  @override
  String get depositAccount => 'Deposit account';

  @override
  String get addALiquidAccountFirst => 'Add a liquid account first';

  @override
  String get choosePayoutAccount => 'Choose payout account';

  @override
  String get wherePeriodicPayoutsWillBe =>
      'Where periodic payouts will be deposited';

  @override
  String get whereDidThePrincipalCome => 'Where did the principal come from?';

  @override
  String get alreadyInBank => 'Already in bank';

  @override
  String get fromMyAccount => 'From my account';

  @override
  String get noWalletWillBeDeducted =>
      'No wallet will be deducted — make sure it is not counted elsewhere.';

  @override
  String get sourceAccount => 'Source account';

  @override
  String get selectSourceAccount => 'Select source account';

  @override
  String get couldNotFetchRateAutomatically =>
      'Could not fetch rate automatically — enter manually';

  @override
  String get certificatePreview => 'Certificate preview';

  @override
  String get principal => 'Principal';

  @override
  String get expectedPayout => 'Expected payout';

  @override
  String get firstExpectedPayout => 'First expected payout';

  @override
  String get maturityDate => 'Maturity date';

  @override
  String get depositAccount2 => 'Deposit account';

  @override
  String get capitalTransfer => 'Capital transfer';

  @override
  String get netWorthImpact0 => 'Net worth impact: 0';

  @override
  String get netWorthImpact => 'Net worth impact';

  @override
  String get whichAccountDoYouUsually =>
      'Which account do you usually pay this card from?';

  @override
  String get defaultPaymentAccount => 'Default payment account';

  @override
  String get skipForNow2 => 'Skip for now';

  @override
  String get noCashBankOrE =>
      'No cash, bank, or e-wallet accounts available yet — you can skip for now.';

  @override
  String get selectingAnAccountOnlyPre =>
      'Selecting an account only pre-fills Pay card and deducts nothing now.';

  @override
  String get startingBalanceSource => 'Starting balance source';

  @override
  String get chooseAnExistingAccountIf =>
      'Choose an existing account if the opening balance comes from it.';

  @override
  String get noDeductionFromAnotherAccount =>
      'No deduction from another account';

  @override
  String get applyToWhichMonths => 'Apply to which months?';

  @override
  String get chooseWhetherThisLimitApplies =>
      'Choose whether this limit applies only this month or to future months too.';

  @override
  String get thisMonthOnly => 'This month only';

  @override
  String get fromNowOn => 'From now on';

  @override
  String get chooseWhetherThisChangeIs =>
      'Choose whether this change is temporary or ongoing';

  @override
  String get appliesThisLimitToThis =>
      'Applies this limit to this month and every month ahead';

  @override
  String get exceedsGroupBudget => 'Exceeds group budget';

  @override
  String get budgetRemoved2 => 'Budget removed';

  @override
  String get categoryRemovedFromGroup => 'Category removed from group';

  @override
  String get categoryMovedToGroup => 'Category moved to group';

  @override
  String get moveToGroup => 'Move to group';

  @override
  String get removeLimit => 'Remove limit';

  @override
  String get setBudget3 => 'Set budget';

  @override
  String get removeBudget => 'Remove budget';

  @override
  String get changeGroup => 'Change group';

  @override
  String get removeFromGroup => 'Remove from group';

  @override
  String get acrossAllYourAccounts => 'Across all your accounts';

  @override
  String get noCap => 'No cap';

  @override
  String get setAMonthlyLimitTo => 'Set a monthly limit to track what\'s left';

  @override
  String get someForeignCurrencyTransactionsAre =>
      'Some foreign-currency transactions are excluded because an exchange rate is unavailable. The spending total may be incomplete.';

  @override
  String get otherSpending => 'Other spending';

  @override
  String get uncategorizedHiddenCategoriesTransferFees =>
      'Uncategorized, hidden categories & transfer fees';

  @override
  String get allCategoriesHaveABudget =>
      'All categories have a budget set for this period';

  @override
  String get addCategory3 => 'Add category';

  @override
  String get custom => 'Custom';

  @override
  String get howMuchDoYouWant =>
      'How much do you want to allow this group this period?';

  @override
  String get groupBudget => 'Group Budget';

  @override
  String get independentGroupLimit => 'Independent group limit';

  @override
  String get independentCapForTheGroup =>
      'Independent cap for the group; never double-counts child category limits.';

  @override
  String get saveGroupBudget => 'Save group budget';

  @override
  String get removeGroupLimit => 'Remove group limit';

  @override
  String get mmm => 'MMM';

  @override
  String get couldNotRefreshBudget => 'Could not refresh budget';

  @override
  String get noMatchingCategories => 'No matching categories';

  @override
  String get allCategoriesAreOrganizedIn =>
      'All categories are organized in groups';

  @override
  String get defaultOrder => 'Default order';

  @override
  String get mostUsed2 => 'Most used';

  @override
  String get leastUsed => 'Least used';

  @override
  String get aZ => 'A → Z';

  @override
  String get newCategory2 => 'New Category';

  @override
  String get knowWhatLeavesEveryMonth => 'Know what leaves every month';

  @override
  String get addASubscription => 'Add a subscription';

  @override
  String get perYear2 => 'Per year';

  @override
  String get perMonth2 => 'Per month';

  @override
  String get mo2 => 'Mo';

  @override
  String get yr => 'Yr';

  @override
  String get yourSubscriptions => 'Your subscriptions';

  @override
  String get weekly => 'Weekly';

  @override
  String get quarterly => 'Quarterly';

  @override
  String get searchServices => 'Search services...';

  @override
  String get customSubscription => 'Custom Subscription';

  @override
  String get addAnyServiceManually => 'Add any service manually';

  @override
  String get noMatchingServicesFound => 'No matching services found';

  @override
  String get popular3 => 'POPULAR';

  @override
  String get browseAllServices => 'Browse all services';

  @override
  String get recurringSubscription => 'Recurring subscription';

  @override
  String get serviceName => 'SERVICE NAME';

  @override
  String get eGGymInternetNetflix => 'e.g., Gym, Internet, Netflix';

  @override
  String get billingCycle => 'BILLING CYCLE';

  @override
  String get nextRenewal => 'Next renewal';

  @override
  String get category3 => 'Category';

  @override
  String get category4 => 'Category';

  @override
  String get paymentAccount => 'Payment account';

  @override
  String get recordingMode => 'RECORDING MODE';

  @override
  String get manualMe => 'Manual (Me)';

  @override
  String get autoAdd => 'Auto-add';

  @override
  String get youConfirmEachRenewalManually =>
      'You confirm each renewal manually; nothing is deducted automatically.';

  @override
  String get automaticallyRecordedOnEachRenewal =>
      'Automatically recorded on each renewal date.';

  @override
  String get notesOptional2 => 'Notes (optional)...';

  @override
  String get addSubscription => 'Add subscription';

  @override
  String get noPayoutRecordedYet => 'No payout recorded yet';

  @override
  String get paused => 'Paused';

  @override
  String get activeAutoAdd => 'Active · Auto-add';

  @override
  String get activeManual => 'Active · Manual';

  @override
  String get nextPayout => 'Next payout';

  @override
  String get paused2 => 'Paused';

  @override
  String get lastPayout => 'Last payout';

  @override
  String get on => 'ON';

  @override
  String get off => 'OFF';

  @override
  String get expectedIncomeIsInformationalMoney =>
      'Expected income is informational — Money Flow updates only when a payout is recorded.';

  @override
  String get recordIncome3 => 'Record income';

  @override
  String get frequency => 'Frequency';

  @override
  String get nextExpected => 'Next expected';

  @override
  String get notes => 'Notes';

  @override
  String get recentPayouts => 'Recent payouts';

  @override
  String get pauseSource => 'Pause source';

  @override
  String get resumeSource => 'Resume source';

  @override
  String get deleteSource => 'Delete source';

  @override
  String get paymentDate => 'Payment date';

  @override
  String get enterAmount0 => 'Enter amount > 0';

  @override
  String get enterAValidExchangeRate => 'Enter a valid exchange rate';

  @override
  String get record => 'Record';

  @override
  String get deleteIncomeSource => 'Delete income source';

  @override
  String get alsoDeletePastRecordedTransactions =>
      'Also delete past recorded transactions';

  @override
  String get weekly2 => 'Weekly';

  @override
  String get monthly2 => 'Monthly';

  @override
  String get yearly2 => 'Yearly';

  @override
  String get recurringIncome => 'Recurring income';

  @override
  String get expectedEachMonth => 'Expected each month';

  @override
  String get activeSourcesTotalExpectationsDo =>
      'Active sources total — expectations do not change balances until recorded';

  @override
  String get receivedThisCycle => 'Received this cycle';

  @override
  String get spentThisCycle => 'Spent this cycle';

  @override
  String get overspentBy => 'Overspent by';

  @override
  String get leftOver2 => 'Left over';

  @override
  String get sources => 'Sources';

  @override
  String get noIncomeSetUpYet => 'No income set up yet';

  @override
  String get addYourSalaryAndAnything =>
      'Add your salary and anything else that arrives regularly.';

  @override
  String get addRecurringIncome => 'Add recurring income';

  @override
  String get addBankCertificate => 'Add bank certificate';

  @override
  String get searchCategories3 => 'Search categories...';

  @override
  String get noMatchingCategoriesFound2 => 'No matching categories found';

  @override
  String get noCategoriesAvailable3 => 'No categories available';

  @override
  String get enterIncomeSourceName => 'Enter income source name';

  @override
  String get enterAValidAmountGreater =>
      'Enter a valid amount greater than zero';

  @override
  String get selectADepositAccount => 'Select a deposit account';

  @override
  String get enterAValidCustomInterval => 'Enter a valid custom interval';

  @override
  String get monthly3 => 'Monthly';

  @override
  String get lbl3m => '3M';

  @override
  String get yearly3 => 'Yearly';

  @override
  String get custom2 => 'Custom';

  @override
  String get days => 'Days';

  @override
  String get weeks => 'Weeks';

  @override
  String get months => 'Months';

  @override
  String get years => 'Years';

  @override
  String get editIncomeSource => 'Edit income source';

  @override
  String get incomeSource => 'Income source';

  @override
  String get eGSalary => 'e.g. Salary';

  @override
  String get aClearNameForThis =>
      'A clear name for this income source, e.g. Monthly Salary or Freelance';

  @override
  String get expectedAmount => 'Expected amount';

  @override
  String get referenceEstimateOnlyItWill =>
      'Reference estimate only; it will not affect your balance until recorded or auto-added';

  @override
  String get howOften => 'How often';

  @override
  String get every => 'Every';

  @override
  String get unit => 'Unit';

  @override
  String get nextExpected2 => 'Next expected';

  @override
  String get fetchingLiveExchangeRate => 'Fetching live exchange rate...';

  @override
  String get couldNotFetchExchangeRate =>
      'Could not fetch exchange rate; enter it manually or tap refresh.';

  @override
  String get whoAddsIt => 'Who adds it';

  @override
  String get me => 'Me';

  @override
  String get yourBalanceStaysUnchangedUntil =>
      'Your balance stays unchanged until you tap Record payment and confirm the amount & date.';

  @override
  String get noteAutoAddAutomaticallyCreates =>
      'Note: Auto-add automatically creates a real income transaction and credits your deposit account on the scheduled date without manual confirmation. You can pause it anytime without deleting past transactions.';

  @override
  String get optionalExtraDetailsToHelp =>
      'Optional extra details to help you track this income source';

  @override
  String get saveSource => 'Save source';

  @override
  String get whatYourSourcesAddUp =>
      'What your sources add up to — not what has arrived yet';

  @override
  String get overspentBy2 => 'Overspent by';

  @override
  String get enterAValidStatementBillAmount =>
      'Enter a valid statement bill amount.';

  @override
  String get dueDateCannotBeEarlierThan =>
      'Due date cannot be earlier than closing date.';

  @override
  String get enterATitleForTheExisting =>
      'Enter a title for the existing installment.';

  @override
  String get installmentMonthsMustBeAtLeast =>
      'Installment months must be at least 1.';

  @override
  String get creditCardOpening => 'Credit card opening';

  @override
  String get splitYourExistingCardBalance => 'Split your existing card balance';

  @override
  String get saveContinue => 'Save & continue';

  @override
  String get saveSplit => 'Save Split';

  @override
  String get lastStatementBillOptional => 'Last statement bill (optional)';

  @override
  String get wasThisBillAlreadyPaid => 'Was this bill already paid?';

  @override
  String get yesPaid => 'Yes, paid';

  @override
  String get noUnpaid => 'No, unpaid';

  @override
  String get closedOn => 'Closed on';

  @override
  String get dueOn => 'Due on';

  @override
  String get doYouHaveExistingInstallments =>
      'Do you have existing installments?';

  @override
  String get installmentTitle => 'Installment title';

  @override
  String get eGMacbookAirPhone => 'e.g. MacBook Air, Phone...';

  @override
  String get amount2 => 'Amount';

  @override
  String get months2 => 'Months';

  @override
  String get addInstallment => 'Add installment';

  @override
  String get selectAccount2 => 'Select account';

  @override
  String get cannotUpdateCreditCardWhileOffline =>
      'Cannot update credit card while offline.';

  @override
  String get enterAValidCreditLimit => 'Enter a valid credit limit';

  @override
  String get enterADayBetween1And => 'Enter a day between 1 and 31';

  @override
  String get invalidPercent => 'Invalid percent';

  @override
  String get useAPercentAbove0And =>
      'Use a percent above 0 and up to 100, like 5.';

  @override
  String get ok => 'OK';

  @override
  String get cash4 => 'Cash';

  @override
  String get cannotDeleteTheDefaultAccount =>
      'Cannot delete the default account';

  @override
  String get deleteAccount2 => 'Delete Account';

  @override
  String get paidInFull => 'Paid in full';

  @override
  String get partiallyPaid => 'Partially paid';

  @override
  String get overdue => 'Overdue';

  @override
  String get unpaid => 'Unpaid';

  @override
  String get addBillAmount => 'Add bill amount';

  @override
  String get recordYourCycleStatementBillAnd =>
      'Record your cycle statement bill and due date.';

  @override
  String get enterAValidStatementAmount => 'Enter a valid statement amount.';

  @override
  String get closingDate => 'Closing date';

  @override
  String get dueDate => 'Due date';

  @override
  String get eGDecemberCycleStatement => 'e.g. December cycle statement';

  @override
  String get whichAccountDoYouUsuallyPay =>
      'Which account do you usually pay from?';

  @override
  String get noBalanceOwedToPay => 'No balance owed to pay.';

  @override
  String get addACashBankOrE => 'Add a cash, bank, or e-wallet account first.';

  @override
  String get payCard => 'Pay card';

  @override
  String get confirmPayment => 'Confirm Payment';

  @override
  String get enterAPaymentAmountGreaterThan =>
      'Enter a payment amount greater than zero.';

  @override
  String get selectedWalletMustBeSyncedFirst =>
      'Selected wallet must be synced first.';

  @override
  String get yourSavedDefaultPaymentAccountWas =>
      'Your saved default payment account was deleted or is no longer valid. Please choose another account.';

  @override
  String get payingToward => 'Paying toward';

  @override
  String get statementBillGeneralBalance => 'Statement bill / General balance';

  @override
  String get generalBalance => 'General balance';

  @override
  String get close2 => 'Close';

  @override
  String get editInstallment => 'Edit installment';

  @override
  String get splitAPurchaseIntoMonthlyPayments =>
      'Split a purchase into monthly payments and track due dates.';

  @override
  String get enterValidInstallmentDetails => 'Enter valid installment details.';

  @override
  String get alreadyInBalance => 'Already in balance';

  @override
  String get newPurchase => 'New purchase';

  @override
  String get noNewExpenseAddedSplitsPart =>
      'No new expense added — splits part of your current card balance.';

  @override
  String get addsThePurchaseToYourCard =>
      'Adds the purchase to your card debt and records a new expense.';

  @override
  String get title3 => 'Title';

  @override
  String get eGIphone16ProLaptop => 'e.g. iPhone 16 Pro, Laptop...';

  @override
  String get totalAmount2 => 'Total amount';

  @override
  String get months3 => 'Months';

  @override
  String get interest => 'Interest';

  @override
  String get totalInterestOverPlan => 'Total interest over plan';

  @override
  String get firstInstallmentDate => 'First installment date';

  @override
  String get syncYourRealCardLimitAnd =>
      'Sync your real card limit and record any difference.';

  @override
  String get updateRecord => 'Update & Record';

  @override
  String get availableCreditMustBeBetween0 =>
      'Available credit must be between 0 and credit limit.';

  @override
  String get reasonOptional => 'Reason (optional)';

  @override
  String get eGBankFeeCashbackAdjustment =>
      'e.g. Bank fee, cashback, adjustment';

  @override
  String get overdue2 => 'Overdue';

  @override
  String get en => 'en';

  @override
  String get limit => 'Limit';

  @override
  String get available2 => 'Available';

  @override
  String get used => 'Used';

  @override
  String get statement => 'Statement';

  @override
  String get dueIn => 'Due in';

  @override
  String get confirmLegacyCardBalance => 'Confirm legacy card balance';

  @override
  String get confirmYourCurrentAvailableCreditBefore =>
      'Confirm your current available credit before relying on statement details.';

  @override
  String get updateAvailableCredit => 'Update available credit';

  @override
  String get confirmCurrent => 'Confirm current';

  @override
  String get statementCycle => 'Statement & Cycle';

  @override
  String get statementBill => 'Statement bill';

  @override
  String get noBillAdded => 'No bill added';

  @override
  String get nextPaymentDue => 'Next payment due';

  @override
  String get none2 => 'None';

  @override
  String get purchasesCurrentCycle => 'Purchases (current cycle)';

  @override
  String get futureInstallments => 'Future installments';

  @override
  String get dueNow => 'Due now';

  @override
  String get savedAccountDeletedOrInvalidChoose =>
      'Saved account deleted or invalid — choose another';

  @override
  String get notSet2 => 'Not set';

  @override
  String get change => 'Change';

  @override
  String get choose => 'Choose';

  @override
  String get installmentPlans => 'Installment plans';

  @override
  String get noInstallmentPlans => 'No installment plans.';

  @override
  String get deleteInstallment => 'Delete Installment';

  @override
  String get manage2 => 'Manage';

  @override
  String get setCurrentStatementBillAmount =>
      'Set current statement bill amount';

  @override
  String get adjustAvailableCreditManually =>
      'Adjust available credit manually';

  @override
  String get splitExistingBalance => 'Split existing balance';

  @override
  String get splitBalanceBetweenBillInstallments =>
      'Split balance between bill & installments';

  @override
  String get creditCard => 'Credit Card';

  @override
  String get cardNumbers2 => 'Card numbers';

  @override
  String get smsPhrases2 => 'SMS phrases';

  @override
  String get countedInTotals2 => 'Counted in totals';

  @override
  String get incompleteValuation => '-- · Incomplete valuation';

  @override
  String get portfolioPerformanceAppearsAfterTwoReal =>
      'Portfolio performance appears after two real valuations are available.';

  @override
  String get topUp6 => 'Top up';

  @override
  String get archivedPortfolioReadOnlyIncludedIn =>
      'Archived portfolio (read-only — included in Net Worth)';

  @override
  String get closedPortfolioReadOnlyHistoryLocked =>
      'Closed portfolio (read-only — history locked)';

  @override
  String get restore => 'Restore';

  @override
  String get cash5 => 'Cash';

  @override
  String get putIn => 'Put in';

  @override
  String get tookOut => 'Took out';

  @override
  String get realizedPL => 'Realized P&L';

  @override
  String get worthNow => 'Worth now';

  @override
  String get simpleReturn => 'Simple return';

  @override
  String get noActiveHoldingsYetTapBuy =>
      'No active holdings yet. Tap \"Buy\" to start.';

  @override
  String get manage3 => 'Manage';

  @override
  String get buy2 => 'Buy';

  @override
  String get addAStockOrCoinTo => 'Add a stock or coin to this portfolio';

  @override
  String get moveMoneyInFromAnotherAccount =>
      'Move money in from another account';

  @override
  String get withdraw5 => 'Withdraw';

  @override
  String get moveMoneyBackToAnotherAccount =>
      'Move money back to another account';

  @override
  String get noCashAvailableInPortfolioTo =>
      'No cash available in portfolio to withdraw.';

  @override
  String get archiveOrClose => 'Archive or close';

  @override
  String get hideOrPermanentlyClosePortfolio =>
      'Hide or permanently close portfolio';

  @override
  String get details2 => 'Details';

  @override
  String get portfolioName => 'Portfolio name';

  @override
  String get brokerPlatform => 'Broker / Platform';

  @override
  String get currency3 => 'Currency';

  @override
  String get status => 'Status';

  @override
  String get live => 'Live';

  @override
  String get delayed => 'Delayed';

  @override
  String get lastClose => 'Last close';

  @override
  String get cached2 => 'Cached';

  @override
  String get manual2 => 'Manual';

  @override
  String get timeUnavailable => ' · Time unavailable';

  @override
  String get incompleteValuation2 => 'incomplete valuation';

  @override
  String get missingHistoricalFx => 'missing historical FX';

  @override
  String get unknownCostHistoricalFx => 'unknown cost & historical FX';

  @override
  String get unknownCostBasis => 'unknown cost basis';

  @override
  String get quantityUnknown => 'Quantity unknown';

  @override
  String get shares => 'shares';

  @override
  String get setQuantityBeforeSelling => 'Set quantity before selling';

  @override
  String get confirmQuantity => 'Confirm quantity';

  @override
  String get priceUnavailable2 => '-- · Price unavailable';

  @override
  String get returnUnavailableBuyCostNotRecorded =>
      'Return unavailable (buy cost not recorded)';

  @override
  String get buyMore => 'Buy more';

  @override
  String get holding => 'Holding';

  @override
  String get unknown => 'Unknown';

  @override
  String get averageCost => 'Average cost';

  @override
  String get notRecorded => 'Not recorded';

  @override
  String get price => 'Price';

  @override
  String get selfReportedChange => 'Self-reported change';

  @override
  String get quantityIsUnknownConfirmHeldQuantity =>
      'Quantity is unknown. Confirm held quantity before selling.';

  @override
  String get legacyQuantity1NeedsConfirmationBefore =>
      'Legacy quantity (1) needs confirmation before selling.';

  @override
  String get confirm2 => 'Confirm';

  @override
  String get manage4 => 'Manage';

  @override
  String get addMoreUnitsToThisHolding => 'Add more units to this holding';

  @override
  String get sellSomeOrAllUnitsOf => 'Sell some or all units of this holding';

  @override
  String get updatePrice => 'Update price';

  @override
  String get setCurrentUnitPriceManually => 'Set current unit price manually';

  @override
  String get priceHistory => 'Price history';

  @override
  String get viewRecordedPriceValuations => 'View recorded price valuations';

  @override
  String get noHistoryYet => 'No history yet.';

  @override
  String get recordedPrices => 'Recorded prices';

  @override
  String get unitPriceHistory => 'Unit price history';

  @override
  String get couldNotLoadPriceHistory => 'Could not load price history';

  @override
  String get noHistoricalPricesForThisPeriod =>
      'No historical prices for this period';

  @override
  String get onePriceAvailableASecondPrice =>
      'One price available; a second price is needed to show a trend';

  @override
  String get tradesValuationsAndLatestPriceThe =>
      'Trades, valuations and latest price; the dashed line is not daily market history';

  @override
  String get historicalMarketPrices => 'Historical market prices';

  @override
  String get createACashBankOrE =>
      'Create a Cash, Bank, or E-Wallet account first.';

  @override
  String get cashToppedUpSuccessfully => 'Cash topped up successfully';

  @override
  String get cashWithdrawnSuccessfully => 'Cash withdrawn successfully';

  @override
  String get selectAccount3 => 'Select Account';

  @override
  String get accountToReceiveSaleProceeds => 'Account to receive sale proceeds';

  @override
  String get sellPosition => 'Sell Position';

  @override
  String get selectPosition => 'Select Position';

  @override
  String get availableToSell => 'Available to sell';

  @override
  String get units => 'units';

  @override
  String get sellQuantity => 'Sell Quantity';

  @override
  String get sellUnitPrice => 'Sell Unit Price';

  @override
  String get fees => 'Fees';

  @override
  String get optional2 => '(optional)';

  @override
  String get depositProceedsTo2 => 'Deposit Proceeds To';

  @override
  String get portfolioCash => 'Portfolio Cash';

  @override
  String get liquidAccount => 'Liquid Account';

  @override
  String get saleDate => 'Sale Date';

  @override
  String get updatePrice2 => 'Update Price';

  @override
  String get currentRecordedPrice => 'Current Recorded Price';

  @override
  String get market => 'Market';

  @override
  String get newUnitPrice => 'New Unit Price';

  @override
  String get newPositionValue => 'New Position Value';

  @override
  String get savePrice => 'Save Price';

  @override
  String get priceHistory2 => 'Price History';

  @override
  String get noVerifiedMarketHistoryOrRecorded =>
      'No verified market history or recorded valuations yet.';

  @override
  String get latestRecordedPrice => 'Latest Recorded Price';

  @override
  String get current => 'Current';

  @override
  String get quantity => 'Quantity';

  @override
  String get unitPrice => 'Unit Price';

  @override
  String get saveChanges2 => 'Save changes';

  @override
  String get deleteTransaction2 => 'Delete Transaction';

  @override
  String get thisWillReverseTheCashAnd =>
      'This will reverse the cash and position impact on both sides.';

  @override
  String get confirmHeldQuantity => 'Confirm held quantity';

  @override
  String get archivePortfolio => 'Archive portfolio';

  @override
  String get closePortfolio => 'Close portfolio';

  @override
  String get writeOffPortfolio => 'Write off portfolio';

  @override
  String get confirmWriteOff => 'Confirm Write-Off';

  @override
  String get thisWritesOffThePortfolioFrom =>
      'This writes off the portfolio from Net Worth and locks history without altering bank balances. Continue?';

  @override
  String get writeOff => 'Write Off';

  @override
  String get gapsIndicateMissingHistoricalPriceFx =>
      'Gaps indicate missing historical price/FX';

  @override
  String get paidFrom2 => 'Paid from';

  @override
  String get chooseWhereThePurchaseWasPaid =>
      'Choose where the purchase was paid from';

  @override
  String get noMoneyWillBeDeductedFrom =>
      'No money will be deducted from an account';

  @override
  String get selectABrokerAndEnterA =>
      'Select a broker and enter a portfolio name.';

  @override
  String get enterAValidValue => 'Enter a valid value.';

  @override
  String get enterAValidQuantity => 'Enter a valid quantity.';

  @override
  String get enterActualBuyPrice => 'Enter actual buy price.';

  @override
  String get selectUpOrDown => 'Select Up or Down.';

  @override
  String get heldAt => 'Held at';

  @override
  String get whatIsIt => 'What is it?';

  @override
  String get aStockAnEtfOrA => 'A stock, an ETF or a coin.';

  @override
  String get searchByNameOrSymbol => 'Search by name or symbol';

  @override
  String get searchByNameOrSymbol2 => 'Search by name or symbol';

  @override
  String get results => 'RESULTS';

  @override
  String get popular4 => 'POPULAR';

  @override
  String get lastClose2 => 'last close';

  @override
  String get whatItSWorth => 'What it\'s worth';

  @override
  String get amountBuyPrice => 'Amount & buy price';

  @override
  String get sharesBuyPrice => 'Shares & buy price';

  @override
  String get whatIsItWorthNow2 => 'What is it worth now?';

  @override
  String get theValueYourAppShowsFor =>
      'The value your app shows for it today.';

  @override
  String get upOrDownOptional => 'Up or down? (optional)';

  @override
  String get up2 => '▲ Up';

  @override
  String get down2 => '▼ Down';

  @override
  String get theNumberUnderItInYour =>
      'The number under it in your app. Leave it empty if you just bought it.';

  @override
  String get howMany => 'How many?';

  @override
  String get averageBuyPricePerShare => 'Average buy price per share';

  @override
  String get backdatedEnterActualPricePaidOn =>
      'Backdated: enter actual price paid on that date';

  @override
  String get brokerageOrPlatformCommissionLeaveAt =>
      'Brokerage or platform commission. Leave at 0 if none.';

  @override
  String get lblWhen => 'When';

  @override
  String get whenYouBoughtThem => 'When you bought them';

  @override
  String get heldAt2 => 'Held at';

  @override
  String get chooseWhereYouHoldIt => 'Choose where you hold it';

  @override
  String get alreadyOwned => 'Already owned';

  @override
  String get thePurchaseCostWillBeDeducted =>
      'The purchase cost will be deducted from portfolio cash.';

  @override
  String get thePurchaseCostWillBeDeducted2 =>
      'The purchase cost will be deducted from this account.';

  @override
  String get noMoneyWillBeDeductedFrom2 =>
      'No money will be deducted from an account.';

  @override
  String get addHolding => 'Add holding';

  @override
  String get whichPortfolio => 'Which portfolio?';

  @override
  String get theAppOrBrokerWhereYou => 'The app or broker where you hold it.';

  @override
  String get newPortfolioBroker => 'New portfolio / broker';

  @override
  String get whereDoYouHoldIt => 'Where do you hold it?';

  @override
  String get yourBrokerOrAppEachOne =>
      'Your broker or app. Each one is its own portfolio, with its own cash.';

  @override
  String get egypt => 'EGYPT';

  @override
  String get usGlobal => 'US & GLOBAL';

  @override
  String get crypto2 => 'CRYPTO';

  @override
  String get countedIn => 'Counted in';

  @override
  String get itsCashAndTotalAreShown =>
      'Its cash and total are shown in this currency. Stocks in another currency are converted.';

  @override
  String get createPortfolio => 'Create Portfolio';

  @override
  String get semiAnnual => 'Semi-annual';

  @override
  String get annual => 'Annual';

  @override
  String get addACashBankOrE2 => 'Add a cash, bank, or e-wallet account first.';

  @override
  String get recordIncome4 => 'Record income';

  @override
  String get recordIncome5 => 'Record income';

  @override
  String get enterAValidAmount => 'Enter a valid amount.';

  @override
  String get eGDecemberPayout => 'e.g. December payout';

  @override
  String get editIncome => 'Edit income';

  @override
  String get exchangeRate => 'Exchange rate';

  @override
  String get note => 'Note';

  @override
  String get yieldSchedule => 'Yield & schedule';

  @override
  String get autoAddIncome => 'Auto-add income';

  @override
  String get deleteSubscription2 => 'Delete Subscription?';

  @override
  String get thisStopsTheRecurringYieldSchedule =>
      'This stops the recurring yield schedule only. Your certificate, principal balance, and past payment history remain untouched.';

  @override
  String get deleteSubscription3 => 'Delete Subscription';

  @override
  String get rate => 'Rate';

  @override
  String get expected => 'Expected';

  @override
  String get dueToday3 => 'Due today';

  @override
  String get matured => 'Matured';

  @override
  String get stopped => 'Stopped';

  @override
  String get recorded => 'Recorded';

  @override
  String get autoAddOn => 'Auto-add ON';

  @override
  String get expectedYieldIsInformationalMoneyFlow =>
      'Expected yield is informational — Money Flow updates only when a payout is recorded.';

  @override
  String get recordIncome6 => 'Record income';

  @override
  String get certificateMatured => 'Certificate matured';

  @override
  String get leaveIt => 'Leave it';

  @override
  String get transferPrincipalToGoal => 'Transfer principal to goal';

  @override
  String get startANewCertificate => 'Start a new certificate';

  @override
  String get maturedPrincipalFullyTransferred =>
      'Matured — principal fully transferred.';

  @override
  String get linkedSavingsGoals => 'Linked savings goals';

  @override
  String get linkToGoal => 'Link to goal';

  @override
  String get noGoalsLinkedYetLinkingCounts =>
      'No goals linked yet. Linking counts this certificate toward a goal without moving money or double-counting.';

  @override
  String get unlink => 'Unlink';

  @override
  String get scheduleDetails => 'Schedule & Details';

  @override
  String get invalidChooseAnother => 'Invalid — choose another';

  @override
  String get started => 'Started';

  @override
  String get noEndDate => 'No end date';

  @override
  String get deleteSubscription4 => 'Delete Subscription';

  @override
  String get paymentHistory => 'Payment history';

  @override
  String get noReceivedPayoutsYet => 'No received payouts yet.';

  @override
  String get auto => 'Auto';

  @override
  String get linkCertificateToAGoal => 'Link certificate to a goal';

  @override
  String get createSavingsGoal => 'Create savings goal';

  @override
  String get savingsGoal => 'Savings goal';

  @override
  String get confirmLink => 'Confirm link';

  @override
  String get transferPrincipalToGoal2 => 'Transfer principal to goal';

  @override
  String get destinationGoalAccount => 'Destination goal / account';

  @override
  String get goal => ' (Goal)';

  @override
  String get selectADestinationAccount => 'Select a destination account';

  @override
  String get enterAValidAmountUpTo =>
      'Enter a valid amount up to the certificate principal';

  @override
  String get confirmTransfer2 => 'Confirm transfer';

  @override
  String get oneMoreThing => 'One more thing';

  @override
  String get addMoneyNow => 'Add money now';

  @override
  String get aOneTimeAmountYouVe =>
      'A one-time amount you\'ve already set aside.';

  @override
  String get backItWithGoldOrA => 'Back it with gold or a certificate';

  @override
  String get nothingMovesTheGoalJustCounts =>
      'Nothing moves — the goal just counts what you already have.';

  @override
  String get iLlDoThisLater => 'I\'ll do this later';

  @override
  String get addMoneyToGoal => 'Add money to goal';

  @override
  String get deductsFromTheSelectedAccountAnd =>
      'Deducts from the selected account and adds to your goal without changing Net Worth.';

  @override
  String get setsAsideCashAlreadyHeldOutside =>
      'Sets aside cash already held outside tracked accounts.';

  @override
  String get addToGoal => 'Add to goal';

  @override
  String get enterAValidAmountGreaterThan =>
      'Enter a valid amount greater than zero.';

  @override
  String get enterAValidExchangeRate2 => 'Enter a valid exchange rate.';

  @override
  String get deductFromAnExistingAccount => 'Deduct from an existing account';

  @override
  String get withdrawFromGoal => 'Withdraw from goal';

  @override
  String get withdrawToAccount => 'Withdraw to account';

  @override
  String get amountExceedsDirectCashAvailableIn =>
      'Amount exceeds direct cash available in this goal.';

  @override
  String get noLiquidAccountAvailableToReceive =>
      'No liquid account available to receive funds.';

  @override
  String get optionalNote => 'Optional note';

  @override
  String get spendFromGoal => 'Spend from goal';

  @override
  String get recordSpend => 'Record spend';

  @override
  String get expenseCategory => 'Expense category';

  @override
  String get optionalNote2 => 'Optional note';

  @override
  String get backGoalWithGoldOrA => 'Back goal with gold or a certificate';

  @override
  String get nothingMovesTheGoalJustCounts2 =>
      'Nothing moves — the goal just counts what you already have without changing balances or Net Worth.';

  @override
  String get countIt => 'Count it';

  @override
  String get certificateOrGoldAsset => 'Certificate or gold asset';

  @override
  String get gold => 'Gold';

  @override
  String get certificate => 'Certificate';

  @override
  String get legacySavingsAccountsAreDeletedFrom =>
      'Legacy savings accounts are deleted from account settings.';

  @override
  String get thisGoalWillBeDeletedAnd =>
      'This goal will be deleted and any linked certificates or gold will be unlinked without affecting their balances.';

  @override
  String get deleteGoal => 'Delete goal';

  @override
  String get noLiquidAccountAvailableToReturn =>
      'No liquid account available to return funds to.';

  @override
  String get returnFundsTo => 'Return funds to';

  @override
  String get editSavingsGoal => 'Edit savings goal';

  @override
  String get enterAGoalName => 'Enter a goal name';

  @override
  String get enterAValidTargetAmount => 'Enter a valid target amount';

  @override
  String get goalName => 'Goal name';

  @override
  String get backGoalWithACertificate => 'Back goal with a certificate';

  @override
  String get nothingMovesTheGoalCountsThe =>
      'Nothing moves — the goal counts the linked certificate without changing balances or Net Worth.';

  @override
  String get bankCertificate => 'Bank certificate';

  @override
  String get overdue3 => 'Overdue';

  @override
  String get behindSchedule => 'Behind schedule';

  @override
  String get notStarted => 'Not started';

  @override
  String get backedByAssets => 'Backed by assets';

  @override
  String get completed => 'Completed';

  @override
  String get onTrack => 'On track';

  @override
  String get youCanChangeTheDateOr =>
      'You can change the date or add more money.';

  @override
  String get addMoneyOrLinkAnAsset =>
      'Add money or link an asset to start this goal.';

  @override
  String get linkedAssetsCountTowardProgressWithout =>
      'Linked assets count toward progress without moving money.';

  @override
  String get editGoal => 'Edit goal';

  @override
  String get savingsGoal2 => 'Savings goal · ';

  @override
  String get lblOf => 'of ';

  @override
  String get setATargetAmount => 'Set a target amount';

  @override
  String get toSeeYourProgress => 'To see your progress';

  @override
  String get progress => 'Progress';

  @override
  String get targetDate => 'Target date';

  @override
  String get directCash => 'Direct cash';

  @override
  String get withdrawable => 'Withdrawable';

  @override
  String get linkedAssets => 'Linked assets';

  @override
  String get backingOnly => 'Backing only';

  @override
  String get legacyAccount => 'Legacy account: ';

  @override
  String get newGoalCash => ' · New goal cash: ';

  @override
  String get loadingGoalDetails => 'Loading goal details…';

  @override
  String get couldNotLoadGoalRetry => 'Could not load goal · Retry';

  @override
  String get saveAbout => 'Save about ';

  @override
  String get perMonth3 => ' per month';

  @override
  String get addMoney => 'Add money';

  @override
  String get linkAsset => 'Link asset';

  @override
  String get withdraw6 => 'Withdraw';

  @override
  String get spend => 'Spend';

  @override
  String get supportingAssets => 'Supporting assets';

  @override
  String get linkCertificate => 'Link certificate';

  @override
  String get noAssetsLinkedToThisGoal => 'No assets linked to this goal yet.';

  @override
  String get recentActivity2 => 'Recent activity';

  @override
  String get noTransactionsRecordedOnThisGoal =>
      'No transactions recorded on this goal yet.';

  @override
  String get topUp7 => 'Top up';

  @override
  String get withdraw7 => 'Withdraw';

  @override
  String get externalExistingBalance => 'External existing balance';

  @override
  String get incomingToSavingsAccount => 'Incoming to savings account';

  @override
  String get outgoingFromSavingsAccount => 'Outgoing from savings account';

  @override
  String get legacy => 'Legacy';

  @override
  String get goal2 => 'Goal';

  @override
  String get readOnly => ' · Read-only';

  @override
  String get reverse => 'Reverse';

  @override
  String get totalSaved => 'Total saved';

  @override
  String get yourGoals => 'Your goals';

  @override
  String get noSavingsGoalsYetStartYour =>
      'No savings goals yet. Start your first goal and track it clearly.';

  @override
  String get overdue4 => 'Overdue';

  @override
  String get behind => 'Behind';

  @override
  String get createGoal => 'Create Goal';

  @override
  String get capitalAddedSuccessfully2 => 'Capital added successfully';

  @override
  String get cannotUpdateAssetWhileOffline =>
      'Cannot update asset while offline.';

  @override
  String get recordAnotherValueToSeeThe =>
      'Record another value to see the chart';

  @override
  String get recent2 => 'Recent';

  @override
  String get valueChange => 'Value change';

  @override
  String get moveMoneyFromAWalletInto =>
      'Move money from a wallet into the fund';

  @override
  String get moveMoneyFromTheFundBack =>
      'Move money from the fund back to a wallet';

  @override
  String get recordItsCurrentValueToTrack =>
      'Record its current value to track gains or losses';

  @override
  String get addTransaction2 => 'Add Transaction';

  @override
  String get recordOperatingIncomeOrExpenseIn =>
      'Record operating income or expense in a wallet; market value stays the same';

  @override
  String get moveCapitalFromAFinancialAccount =>
      'Move capital from a financial account into this asset without assuming market change';

  @override
  String get withdrawRecoverableCapitalFromThisAsset =>
      'Withdraw recoverable capital from this asset back into a financial account';

  @override
  String get recordTheCurrentMarketValueManually =>
      'Record the current market value manually without moving money';

  @override
  String get yearlyValueEstimate => 'Yearly value estimate';

  @override
  String get movesOnlyWhenYouRecordIt => 'Moves only when you record it';

  @override
  String get anEstimateTheRecordedValueStays =>
      'An estimate; the recorded value stays unchanged';

  @override
  String get recordTheValueYourselfAndChoose =>
      'Record the value yourself and choose a reminder';

  @override
  String get recordMoneyEarnedByThisAsset =>
      'Record money earned by this asset in a wallet';

  @override
  String get payRunningCostsFromAWallet =>
      'Pay running costs from a wallet; asset value stays the same';

  @override
  String get setWhatItIsWorthToday =>
      'Set what it is worth today to record a gain or loss';

  @override
  String get recordTheSaleAndKeepIts =>
      'Record the sale and keep its history archived';

  @override
  String get removeTheAssetAndChooseWhat =>
      'Remove the asset and choose what happens to its value';

  @override
  String get indicativeEstimate => 'Indicative estimate';

  @override
  String get recordManually => 'Record manually';

  @override
  String get yearlyEstimate => 'Yearly estimate';

  @override
  String get n3Months => '3 months';

  @override
  String get n6Months => '6 months';

  @override
  String get never2 => 'Never';

  @override
  String get up3 => 'Up';

  @override
  String get down3 => 'Down';

  @override
  String get howValueUpdates => 'How value updates';

  @override
  String get yearlyChange => 'Yearly change';

  @override
  String get year => '% / year';

  @override
  String get estimatedToday => 'Estimated today';

  @override
  String get basedOnLastRecorded => 'Based on last recorded';

  @override
  String get movesOnlyWhenYouRecordIt2 => 'Moves only when you record it';

  @override
  String get currentRecordedValue => 'Current recorded value';

  @override
  String get valueUpdateReminder => 'Value update reminder';

  @override
  String get yourRecordedValueCountsTowardNet =>
      'Your recorded value counts toward net worth, while the yearly estimate is for preview only and does not change it.';

  @override
  String get enterARateAbove0And => 'Enter a rate above 0% and at most 100%';

  @override
  String get purchaseAddedSuccessfully => 'Purchase added successfully';

  @override
  String get operationRecordedSuccessfully => 'Operation recorded successfully';

  @override
  String get allAccounts5 => 'All accounts';

  @override
  String get failedToLoadMoneyFlow => 'Failed to load money flow';

  @override
  String get lblIn => 'In';

  @override
  String get out => 'Out';

  @override
  String get byCycle => 'BY CYCLE';

  @override
  String get yourCycleHistoryBuildsUpFrom =>
      'Your cycle history builds up from next cycle.';

  @override
  String get dailySpending => 'Daily spending';

  @override
  String get failedToLoadDailySpending => 'Failed to load daily spending';

  @override
  String get noEarlierCycleToCompareAgainst =>
      'No earlier cycle to compare against yet';

  @override
  String get aboveYourUsualDay => 'Above your usual day';

  @override
  String get usualDay => 'Usual day';

  @override
  String get notEnoughPastDataForA =>
      'Not enough past data for a usual-spending line';

  @override
  String get day1 => 'Day 1';

  @override
  String get soFar => 'So far';

  @override
  String get usualByNow => 'Usual by now';

  @override
  String get onTrackFor => 'On track for';

  @override
  String get whatIsPace => 'What is Pace?';

  @override
  String get yourRunningTotalThisCycleAgainst =>
      'Your running total this cycle, against what you had normally spent by the same day over your last 2 cycles.\n\nCycles vary between 28 and 31 days, so they\'re lined up by day number rather than by date. Above the dashed line means you\'re spending faster than usual, with time left to change it.';

  @override
  String get incomeBreakdown2 => 'Income breakdown';

  @override
  String get failedToLoadIncomeBreakdown => 'Failed to load income breakdown';

  @override
  String get whereItGoes2 => 'Where it goes';

  @override
  String get savings => 'Savings';

  @override
  String get whereItComesFrom => 'Where it comes from';

  @override
  String get noIncomeRecordedThisMonth => 'No income recorded this month';

  @override
  String get tapARowToSeeIts => 'Tap a row to see its transactions.';

  @override
  String get whatChanged => 'What changed';

  @override
  String get failedToLoadChanges => 'Failed to load changes';

  @override
  String get nothingToCompareYetOnceYou =>
      'Nothing to compare yet. Once you have a full cycle behind you, this shows what moved.';

  @override
  String get whatIsThis => 'What is this?';

  @override
  String get eachCategoryThisCycleAgainstThe =>
      'Each category this cycle against the same category last cycle. Bars to the right rose, bars to the left fell.\n\nSorted by how much each moved in money, not by percentage. A category that doubled from a small base moves less than a big one that rose a little.';

  @override
  String get cached3 => 'Cached';

  @override
  String get partial => 'Partial';

  @override
  String get loadingWealth => 'Loading wealth...';

  @override
  String get couldNotLoadWealthData => 'Could not load wealth data';

  @override
  String get noSpendableAccountsYet => 'No spendable accounts yet';

  @override
  String get expectedCertificateYieldNotYetReceived =>
      'Expected certificate yield (not yet received)';

  @override
  String get addedToMoneyFlowIncomeOnly =>
      'Added to Money Flow Income only when actually received';

  @override
  String get loadingWealthHistory => 'Loading wealth history...';

  @override
  String get failedToLoadWealthHistory => 'Failed to load wealth history';

  @override
  String get currentValueOnlyNoHistoricalTrend =>
      'Current value only — no historical trend yet';

  @override
  String get noHistoricalTrendDataYet => 'No historical trend data yet';

  @override
  String get transferBetweenAccounts => 'Transfer between accounts';

  @override
  String deleteGoalNamed(String name) {
    return 'Delete \"$name\"';
  }
}
