import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @aboutUs.
  ///
  /// In en, this message translates to:
  /// **'About Us'**
  String get aboutUs;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @accountCreatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Account created successfully!'**
  String get accountCreatedSuccess;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send Code'**
  String get sendCode;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @addDeposit.
  ///
  /// In en, this message translates to:
  /// **'Add Deposit'**
  String get addDeposit;

  /// No description provided for @addTransaction.
  ///
  /// In en, this message translates to:
  /// **'Add Transaction'**
  String get addTransaction;

  /// No description provided for @addWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Add Withdrawal'**
  String get addWithdrawal;

  /// No description provided for @addYourFirstTransaction.
  ///
  /// In en, this message translates to:
  /// **'Add your first transaction'**
  String get addYourFirstTransaction;

  /// No description provided for @advancedSettings.
  ///
  /// In en, this message translates to:
  /// **'Advanced Settings'**
  String get advancedSettings;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @allTransactionsInOnePlace.
  ///
  /// In en, this message translates to:
  /// **'All your transactions in one place'**
  String get allTransactionsInOnePlace;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @amountGreaterThanZero.
  ///
  /// In en, this message translates to:
  /// **'Amount must be greater than 0'**
  String get amountGreaterThanZero;

  /// No description provided for @analytics.
  ///
  /// In en, this message translates to:
  /// **'Wealth'**
  String get analytics;

  /// No description provided for @couldNotLoadAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load analytics'**
  String get couldNotLoadAnalytics;

  /// No description provided for @previousPeriod.
  ///
  /// In en, this message translates to:
  /// **'Previous period'**
  String get previousPeriod;

  /// No description provided for @savingsRate.
  ///
  /// In en, this message translates to:
  /// **'Savings Rate'**
  String get savingsRate;

  /// No description provided for @vsPreviousPeriod.
  ///
  /// In en, this message translates to:
  /// **'vs previous period'**
  String get vsPreviousPeriod;

  /// No description provided for @any.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get any;

  /// No description provided for @app.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get app;

  /// No description provided for @appIcon.
  ///
  /// In en, this message translates to:
  /// **'App Icon'**
  String get appIcon;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get appLanguage;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Mahfazti'**
  String get appTitle;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get arabic;

  /// No description provided for @authenticationSettings.
  ///
  /// In en, this message translates to:
  /// **'Authentication Settings'**
  String get authenticationSettings;

  /// No description provided for @bar.
  ///
  /// In en, this message translates to:
  /// **'Bar'**
  String get bar;

  /// No description provided for @biggestSpend.
  ///
  /// In en, this message translates to:
  /// **'Biggest spend'**
  String get biggestSpend;

  /// No description provided for @biometricAuthenticationFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed'**
  String get biometricAuthenticationFailed;

  /// No description provided for @biometricAuthenticationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use Face ID / Fingerprint to log in'**
  String get biometricAuthenticationSubtitle;

  /// No description provided for @biometricDisabledSuccess.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication disabled'**
  String get biometricDisabledSuccess;

  /// No description provided for @biometricEnableFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not enable biometric authentication'**
  String get biometricEnableFailed;

  /// No description provided for @biometricEnabledSuccess.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication enabled'**
  String get biometricEnabledSuccess;

  /// No description provided for @biometricLoginDescription.
  ///
  /// In en, this message translates to:
  /// **'You can use {biometricName} for faster and more secure login.'**
  String biometricLoginDescription(Object biometricName);

  /// No description provided for @budget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budget;

  /// No description provided for @budgetOverview.
  ///
  /// In en, this message translates to:
  /// **'Budget Overview'**
  String get budgetOverview;

  /// No description provided for @budgetTip.
  ///
  /// In en, this message translates to:
  /// **'Budget Tip'**
  String get budgetTip;

  /// No description provided for @budgetUpdated.
  ///
  /// In en, this message translates to:
  /// **'Budget updated to {amount}'**
  String budgetUpdated(Object amount);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @cancelAnytime.
  ///
  /// In en, this message translates to:
  /// **'You can cancel anytime'**
  String get cancelAnytime;

  /// No description provided for @cannotOpenStore.
  ///
  /// In en, this message translates to:
  /// **'Cannot open store'**
  String get cannotOpenStore;

  /// No description provided for @cannotOpenUrl.
  ///
  /// In en, this message translates to:
  /// **'Cannot open URL'**
  String get cannotOpenUrl;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @categoryBills.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get categoryBills;

  /// No description provided for @categoryEducation.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get categoryEducation;

  /// No description provided for @categoryEntertainment.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get categoryEntertainment;

  /// No description provided for @categoryFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get categoryFood;

  /// No description provided for @categoryFoodDining.
  ///
  /// In en, this message translates to:
  /// **'Food & Dining'**
  String get categoryFoodDining;

  /// No description provided for @categoryFreelance.
  ///
  /// In en, this message translates to:
  /// **'Freelance'**
  String get categoryFreelance;

  /// No description provided for @categoryHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get categoryHealth;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// No description provided for @categorySalary.
  ///
  /// In en, this message translates to:
  /// **'Salary'**
  String get categorySalary;

  /// No description provided for @categoryShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get categoryShopping;

  /// No description provided for @categoryTransportation.
  ///
  /// In en, this message translates to:
  /// **'Transportation'**
  String get categoryTransportation;

  /// No description provided for @categoryUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get categoryUtilities;

  /// No description provided for @changeAppIcon.
  ///
  /// In en, this message translates to:
  /// **'Change App Icon'**
  String get changeAppIcon;

  /// No description provided for @changeAppLanguage.
  ///
  /// In en, this message translates to:
  /// **'Change app language'**
  String get changeAppLanguage;

  /// No description provided for @changePasscode.
  ///
  /// In en, this message translates to:
  /// **'Change Passcode'**
  String get changePasscode;

  /// No description provided for @chartVisualization.
  ///
  /// In en, this message translates to:
  /// **'Chart Visualization'**
  String get chartVisualization;

  /// No description provided for @chooseNewPasscodeDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a new 6-digit passcode'**
  String get chooseNewPasscodeDescription;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @closeAccount.
  ///
  /// In en, this message translates to:
  /// **'Close Account'**
  String get closeAccount;

  /// No description provided for @confirmCloseAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get confirmCloseAccountTitle;

  /// No description provided for @closeAccountConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Your account data will be deleted permanently. Cancel any renewing subscription separately in the app store.'**
  String get closeAccountConfirmation;

  /// No description provided for @closeAccountPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Current password (if any)'**
  String get closeAccountPasswordHint;

  /// No description provided for @closeAccountContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get closeAccountContinue;

  /// No description provided for @closeAccountFinalTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get closeAccountFinalTitle;

  /// No description provided for @closeAccountFinalMessage.
  ///
  /// In en, this message translates to:
  /// **'This is the final step. Your financial data will be deleted permanently and cannot be restored.'**
  String get closeAccountFinalMessage;

  /// No description provided for @closeAccountFinalAction.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get closeAccountFinalAction;

  /// No description provided for @closeAccountDeleting.
  ///
  /// In en, this message translates to:
  /// **'Closing account...'**
  String get closeAccountDeleting;

  /// No description provided for @closeAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not close account. Please try again.'**
  String get closeAccountFailed;

  /// No description provided for @codeResent.
  ///
  /// In en, this message translates to:
  /// **'Code resent'**
  String get codeResent;

  /// No description provided for @codeResentTo.
  ///
  /// In en, this message translates to:
  /// **'Code resent to {email}'**
  String codeResentTo(Object email);

  /// No description provided for @codeVerifiedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Verified successfully! Redirecting...'**
  String get codeVerifiedSuccess;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @completeRegistration.
  ///
  /// In en, this message translates to:
  /// **'Complete Registration'**
  String get completeRegistration;

  /// No description provided for @confirmDeleteTransaction.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{title}\"?'**
  String confirmDeleteTransaction(Object title);

  /// No description provided for @confirmNewPasscode.
  ///
  /// In en, this message translates to:
  /// **'Confirm new passcode'**
  String get confirmNewPasscode;

  /// No description provided for @confirmNewPasscodeDescription.
  ///
  /// In en, this message translates to:
  /// **'Re-enter your new passcode to confirm'**
  String get confirmNewPasscodeDescription;

  /// No description provided for @confirmPasscode.
  ///
  /// In en, this message translates to:
  /// **'Confirm passcode'**
  String get confirmPasscode;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @considerSaving.
  ///
  /// In en, this message translates to:
  /// **'Consider saving 20% of your income.'**
  String get considerSaving;

  /// No description provided for @continueText.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueText;

  /// No description provided for @controlDescription.
  ///
  /// In en, this message translates to:
  /// **'Get accurate reports of your expenses and save smartly'**
  String get controlDescription;

  /// No description provided for @controlYourExpenses.
  ///
  /// In en, this message translates to:
  /// **'Control Your Expenses'**
  String get controlYourExpenses;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @currencyAED.
  ///
  /// In en, this message translates to:
  /// **'UAE Dirham'**
  String get currencyAED;

  /// No description provided for @currencyEGP.
  ///
  /// In en, this message translates to:
  /// **'Egyptian Pound'**
  String get currencyEGP;

  /// No description provided for @currencyEUR.
  ///
  /// In en, this message translates to:
  /// **'Euro'**
  String get currencyEUR;

  /// No description provided for @currencyKWD.
  ///
  /// In en, this message translates to:
  /// **'Kuwaiti Dinar'**
  String get currencyKWD;

  /// No description provided for @currencySAR.
  ///
  /// In en, this message translates to:
  /// **'Saudi Riyal'**
  String get currencySAR;

  /// No description provided for @currencySavedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Currency saved successfully'**
  String get currencySavedSuccess;

  /// No description provided for @currencyUSD.
  ///
  /// In en, this message translates to:
  /// **'US Dollar'**
  String get currencyUSD;

  /// No description provided for @currentIcon.
  ///
  /// In en, this message translates to:
  /// **'Current Icon'**
  String get currentIcon;

  /// No description provided for @currentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current Plan'**
  String get currentPlan;

  /// No description provided for @currentPasscode.
  ///
  /// In en, this message translates to:
  /// **'Current passcode'**
  String get currentPasscode;

  /// No description provided for @customizeYourAppExperience.
  ///
  /// In en, this message translates to:
  /// **'Customize your app experience'**
  String get customizeYourAppExperience;

  /// No description provided for @dailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Daily Avg'**
  String get dailyAverage;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'d ago'**
  String get daysAgo;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteTransaction.
  ///
  /// In en, this message translates to:
  /// **'Delete Transaction'**
  String get deleteTransaction;

  /// No description provided for @depositAddedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Deposit added successfully!'**
  String get depositAddedSuccess;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @descriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Description (Optional)'**
  String get descriptionOptional;

  /// No description provided for @displayMode.
  ///
  /// In en, this message translates to:
  /// **'Display Mode'**
  String get displayMode;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get dontHaveAccount;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @editDeposit.
  ///
  /// In en, this message translates to:
  /// **'Edit Deposit'**
  String get editDeposit;

  /// No description provided for @editWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Edit Withdrawal'**
  String get editWithdrawal;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @emailAlreadyInUse.
  ///
  /// In en, this message translates to:
  /// **'Email already in use'**
  String get emailAlreadyInUse;

  /// No description provided for @emailPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'email'**
  String get emailPlaceholder;

  /// No description provided for @enableBiometric.
  ///
  /// In en, this message translates to:
  /// **'Enable {biometricName}'**
  String enableBiometric(Object biometricName);

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get endDate;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @enterAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter an amount'**
  String get enterAmount;

  /// No description provided for @enterCodeSentToEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code sent to your email'**
  String get enterCodeSentToEmail;

  /// No description provided for @enterCodeSentToEmailForLogin.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code sent to your email'**
  String get enterCodeSentToEmailForLogin;

  /// No description provided for @enterCurrentAndSetNewPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter your current passcode and set a new one'**
  String get enterCurrentAndSetNewPasscode;

  /// No description provided for @enterCurrentPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter current passcode'**
  String get enterCurrentPasscode;

  /// No description provided for @enterFullName.
  ///
  /// In en, this message translates to:
  /// **'Enter full name'**
  String get enterFullName;

  /// No description provided for @enterNewEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter new email'**
  String get enterNewEmail;

  /// No description provided for @enterNewEmailDescription.
  ///
  /// In en, this message translates to:
  /// **'We\'ll send a verification code to your new email address.'**
  String get enterNewEmailDescription;

  /// No description provided for @enterNewPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter new passcode'**
  String get enterNewPasscode;

  /// No description provided for @enterPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter phone number'**
  String get enterPhoneNumber;

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get enterPin;

  /// No description provided for @enterPinDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter your 6-digit PIN to access your wallet'**
  String get enterPinDescription;

  /// No description provided for @enterTitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter a title'**
  String get enterTitle;

  /// No description provided for @enterUserName.
  ///
  /// In en, this message translates to:
  /// **'Enter username'**
  String get enterUserName;

  /// No description provided for @enterValidAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid amount'**
  String get enterValidAmount;

  /// No description provided for @enterValidNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid number'**
  String get enterValidNumber;

  /// No description provided for @enterVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Enter verification code'**
  String get enterVerificationCode;

  /// No description provided for @enterVerificationCodeSentToEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter the verification code we sent to your email'**
  String get enterVerificationCodeSentToEmail;

  /// No description provided for @enterYourDetails.
  ///
  /// In en, this message translates to:
  /// **'Enter your details to complete your account'**
  String get enterYourDetails;

  /// No description provided for @enterYourEmailDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter your email to create an account or log in again'**
  String get enterYourEmailDescription;

  /// No description provided for @enterYourPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter your passcode'**
  String get enterYourPasscode;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @errorDeletingTransaction.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorDeletingTransaction(Object error);

  /// No description provided for @errorLoadingData.
  ///
  /// In en, this message translates to:
  /// **'Failed to load data: {error}'**
  String errorLoadingData(Object error);

  /// No description provided for @errorWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorWithDetails(Object error);

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @expensesByCategory.
  ///
  /// In en, this message translates to:
  /// **'Expenses by Category'**
  String get expensesByCategory;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get failed;

  /// No description provided for @failedToAddTransaction.
  ///
  /// In en, this message translates to:
  /// **'Failed to add transaction: {error}'**
  String failedToAddTransaction(Object error);

  /// No description provided for @failedToDeleteTransaction.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete transaction'**
  String get failedToDeleteTransaction;

  /// No description provided for @failedToDeleteWithError.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete: {error}'**
  String failedToDeleteWithError(Object error);

  /// No description provided for @failedToLoadAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Failed to load analytics: {error}'**
  String failedToLoadAnalytics(Object error);

  /// No description provided for @failedToLoadCategories.
  ///
  /// In en, this message translates to:
  /// **'Failed to load categories: {error}'**
  String failedToLoadCategories(Object error);

  /// No description provided for @failedToLoadInsights.
  ///
  /// In en, this message translates to:
  /// **'Failed to load insights: {error}'**
  String failedToLoadInsights(Object error);

  /// No description provided for @failedToLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Failed to load more: {error}'**
  String failedToLoadMore(Object error);

  /// No description provided for @failedToLoadProfile.
  ///
  /// In en, this message translates to:
  /// **'Failed to load profile: {error}'**
  String failedToLoadProfile(Object error);

  /// No description provided for @failedToLoadTransactions.
  ///
  /// In en, this message translates to:
  /// **'Failed to load transactions: {error}'**
  String failedToLoadTransactions(Object error);

  /// No description provided for @failedToResend.
  ///
  /// In en, this message translates to:
  /// **'Failed to resend'**
  String get failedToResend;

  /// No description provided for @failedToResetPasscode.
  ///
  /// In en, this message translates to:
  /// **'Failed to reset passcode'**
  String get failedToResetPasscode;

  /// No description provided for @failedToSaveCurrency.
  ///
  /// In en, this message translates to:
  /// **'Failed to save currency'**
  String get failedToSaveCurrency;

  /// No description provided for @failedToSendCode.
  ///
  /// In en, this message translates to:
  /// **'Failed to send code'**
  String get failedToSendCode;

  /// No description provided for @failedToUpdateProfile.
  ///
  /// In en, this message translates to:
  /// **'Failed to update profile'**
  String get failedToUpdateProfile;

  /// No description provided for @failedToUpdateTransaction.
  ///
  /// In en, this message translates to:
  /// **'Failed to update transaction: {error}'**
  String failedToUpdateTransaction(Object error);

  /// No description provided for @failedWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String failedWithDetails(Object error);

  /// No description provided for @featureComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Feature coming soon!'**
  String get featureComingSoon;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @filterTransactions.
  ///
  /// In en, this message translates to:
  /// **'Filter Transactions'**
  String get filterTransactions;

  /// No description provided for @followUsOnInstagram.
  ///
  /// In en, this message translates to:
  /// **'Follow us on Instagram'**
  String get followUsOnInstagram;

  /// No description provided for @followUsOnTwitter.
  ///
  /// In en, this message translates to:
  /// **'Follow us on Twitter'**
  String get followUsOnTwitter;

  /// No description provided for @forgot.
  ///
  /// In en, this message translates to:
  /// **'Forgot?'**
  String get forgot;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @forgotPin.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get forgotPin;

  /// No description provided for @forgotPinDescription.
  ///
  /// In en, this message translates to:
  /// **'We\'ll send a new verification code to your email to reset your PIN.'**
  String get forgotPinDescription;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullName;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// No description provided for @groceryShopping.
  ///
  /// In en, this message translates to:
  /// **'Grocery Shopping'**
  String get groceryShopping;

  /// No description provided for @helpSupport.
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get helpSupport;

  /// No description provided for @hideBalances.
  ///
  /// In en, this message translates to:
  /// **'Hide Balances'**
  String get hideBalances;

  /// No description provided for @hideYourBalancesForPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Hide your balances for privacy'**
  String get hideYourBalancesForPrivacy;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'h ago'**
  String get hoursAgo;

  /// No description provided for @income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income;

  /// No description provided for @incomeByCategory.
  ///
  /// In en, this message translates to:
  /// **'Income by Category'**
  String get incomeByCategory;

  /// No description provided for @incorrectPin.
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN'**
  String get incorrectPin;

  /// No description provided for @invalidCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid code'**
  String get invalidCode;

  /// No description provided for @invalidCodePasted.
  ///
  /// In en, this message translates to:
  /// **'Invalid pasted code, please enter 6 digits'**
  String get invalidCodePasted;

  /// No description provided for @invalidPasscode.
  ///
  /// In en, this message translates to:
  /// **'Invalid passcode'**
  String get invalidPasscode;

  /// No description provided for @invalidVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid verification code'**
  String get invalidVerificationCode;

  /// No description provided for @keepDescription.
  ///
  /// In en, this message translates to:
  /// **'Follow your daily savings and watch them grow over time'**
  String get keepDescription;

  /// No description provided for @keepYourSavings.
  ///
  /// In en, this message translates to:
  /// **'Keep Your Savings'**
  String get keepYourSavings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @lastMonthExpenses.
  ///
  /// In en, this message translates to:
  /// **'Last month expenses'**
  String get lastMonthExpenses;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get last7Days;

  /// No description provided for @last30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get last30Days;

  /// No description provided for @last90Days.
  ///
  /// In en, this message translates to:
  /// **'Last 90 days'**
  String get last90Days;

  /// No description provided for @customRange.
  ///
  /// In en, this message translates to:
  /// **'Custom range'**
  String get customRange;

  /// No description provided for @left.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get left;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @likeUsOnFacebook.
  ///
  /// In en, this message translates to:
  /// **'Like us on Facebook'**
  String get likeUsOnFacebook;

  /// No description provided for @line.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get line;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @loginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Login successful!'**
  String get loginSuccess;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @logoutConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutConfirmation;

  /// No description provided for @logoutConfirmationDescription.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutConfirmationDescription;

  /// No description provided for @lostAccessToEmail.
  ///
  /// In en, this message translates to:
  /// **'Lost access to your email?'**
  String get lostAccessToEmail;

  /// No description provided for @mahfaztiPro.
  ///
  /// In en, this message translates to:
  /// **'Mahfazti Pro'**
  String get mahfaztiPro;

  /// No description provided for @manage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage;

  /// No description provided for @manageYourMoneyEasily.
  ///
  /// In en, this message translates to:
  /// **'Manage your money easily'**
  String get manageYourMoneyEasily;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'m ago'**
  String get minutesAgo;

  /// No description provided for @monthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'Monthly Budget'**
  String get monthlyBudget;

  /// No description provided for @monthlyBudgetAmount.
  ///
  /// In en, this message translates to:
  /// **'Monthly Budget Amount'**
  String get monthlyBudgetAmount;

  /// No description provided for @monthlyExpenses.
  ///
  /// In en, this message translates to:
  /// **'Monthly Expenses'**
  String get monthlyExpenses;

  /// No description provided for @monthlyIncome.
  ///
  /// In en, this message translates to:
  /// **'Monthly Income'**
  String get monthlyIncome;

  /// No description provided for @mostPopular.
  ///
  /// In en, this message translates to:
  /// **'Most Popular'**
  String get mostPopular;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @netSavings.
  ///
  /// In en, this message translates to:
  /// **'Net Savings'**
  String get netSavings;

  /// No description provided for @netflixSubscription.
  ///
  /// In en, this message translates to:
  /// **'Netflix Subscription'**
  String get netflixSubscription;

  /// No description provided for @newCodeSentTo.
  ///
  /// In en, this message translates to:
  /// **'New code sent to {email}'**
  String newCodeSentTo(Object email);

  /// No description provided for @newEmailAddressHint.
  ///
  /// In en, this message translates to:
  /// **'New email address'**
  String get newEmailAddressHint;

  /// No description provided for @newPasscode.
  ///
  /// In en, this message translates to:
  /// **'New passcode'**
  String get newPasscode;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @noCategoriesAvailable.
  ///
  /// In en, this message translates to:
  /// **'No categories available'**
  String get noCategoriesAvailable;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get noData;

  /// No description provided for @noDataAvailable.
  ///
  /// In en, this message translates to:
  /// **'No data available'**
  String get noDataAvailable;

  /// No description provided for @noDataInPeriod.
  ///
  /// In en, this message translates to:
  /// **'No data in this period'**
  String get noDataInPeriod;

  /// No description provided for @noExpensesInPeriod.
  ///
  /// In en, this message translates to:
  /// **'No expenses in this period'**
  String get noExpensesInPeriod;

  /// No description provided for @noExpensesThisMonth.
  ///
  /// In en, this message translates to:
  /// **'No expenses this month'**
  String get noExpensesThisMonth;

  /// No description provided for @noIncomeInPeriod.
  ///
  /// In en, this message translates to:
  /// **'No income in this period'**
  String get noIncomeInPeriod;

  /// No description provided for @noMatchingTransactions.
  ///
  /// In en, this message translates to:
  /// **'No matching transactions'**
  String get noMatchingTransactions;

  /// No description provided for @noTransactions.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get noTransactions;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @onlinePurchase.
  ///
  /// In en, this message translates to:
  /// **'Online Purchase'**
  String get onlinePurchase;

  /// No description provided for @overBudget.
  ///
  /// In en, this message translates to:
  /// **'Over Budget'**
  String get overBudget;

  /// No description provided for @passcodeChangedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Passcode changed successfully!'**
  String get passcodeChangedSuccess;

  /// No description provided for @passcodeChangedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Your passcode has been changed successfully.'**
  String get passcodeChangedSuccessfully;

  /// No description provided for @passcodeMustBe6Digits.
  ///
  /// In en, this message translates to:
  /// **'Passcode must be 6 digits'**
  String get passcodeMustBe6Digits;

  /// No description provided for @passcodeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Passcode updated!'**
  String get passcodeUpdated;

  /// No description provided for @passcodesDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passcodes do not match'**
  String get passcodesDoNotMatch;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @pasteCode.
  ///
  /// In en, this message translates to:
  /// **'Paste code'**
  String get pasteCode;

  /// No description provided for @paymentMethods.
  ///
  /// In en, this message translates to:
  /// **'Payment Methods'**
  String get paymentMethods;

  /// No description provided for @permanentlyDeleteYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete your account'**
  String get permanentlyDeleteYourAccount;

  /// No description provided for @personalDetails.
  ///
  /// In en, this message translates to:
  /// **'Personal Details'**
  String get personalDetails;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneNumber;

  /// No description provided for @planDescription.
  ///
  /// In en, this message translates to:
  /// **'Set your budget and track your progress towards your financial goals'**
  String get planDescription;

  /// No description provided for @planYourFuture.
  ///
  /// In en, this message translates to:
  /// **'Plan Your Future'**
  String get planYourFuture;

  /// No description provided for @plansAndSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Plans & Subscriptions'**
  String get plansAndSubscriptions;

  /// No description provided for @plansAndSubscriptionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the plan that fits your needs'**
  String get plansAndSubscriptionsSubtitle;

  /// No description provided for @pleaseConfirmNewPasscode.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your new passcode'**
  String get pleaseConfirmNewPasscode;

  /// No description provided for @pleaseEnterCurrentPasscode.
  ///
  /// In en, this message translates to:
  /// **'Please enter your current passcode'**
  String get pleaseEnterCurrentPasscode;

  /// No description provided for @pleaseEnterFullName.
  ///
  /// In en, this message translates to:
  /// **'Please enter your full name'**
  String get pleaseEnterFullName;

  /// No description provided for @pleaseEnterNewPasscode.
  ///
  /// In en, this message translates to:
  /// **'Please enter a new passcode'**
  String get pleaseEnterNewPasscode;

  /// No description provided for @pleaseEnterPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter your phone number'**
  String get pleaseEnterPhoneNumber;

  /// No description provided for @pleaseEnterUserName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a username'**
  String get pleaseEnterUserName;

  /// No description provided for @pleaseFillAllFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill all fields'**
  String get pleaseFillAllFields;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @profileSettings.
  ///
  /// In en, this message translates to:
  /// **'Profile Settings'**
  String get profileSettings;

  /// No description provided for @profileUpdatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully!'**
  String get profileUpdatedSuccess;

  /// No description provided for @quickFacts.
  ///
  /// In en, this message translates to:
  /// **'Quick Facts'**
  String get quickFacts;

  /// No description provided for @rateUsOnAppStorePlayStore.
  ///
  /// In en, this message translates to:
  /// **'Rate us on App Store/Play Store'**
  String get rateUsOnAppStorePlayStore;

  /// No description provided for @recentTransactions.
  ///
  /// In en, this message translates to:
  /// **'Recent Transactions'**
  String get recentTransactions;

  /// No description provided for @recoveryEnterUsernameOrEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your username or email address to recover your account.'**
  String get recoveryEnterUsernameOrEmail;

  /// No description provided for @recurringInterval.
  ///
  /// In en, this message translates to:
  /// **'Interval'**
  String get recurringInterval;

  /// No description provided for @recurringTransaction.
  ///
  /// In en, this message translates to:
  /// **'Recurring Transaction'**
  String get recurringTransaction;

  /// No description provided for @recurringTransactionDescription.
  ///
  /// In en, this message translates to:
  /// **'Repeat this transaction automatically'**
  String get recurringTransactionDescription;

  /// No description provided for @register.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// No description provided for @registrationCompletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Registration completed successfully!'**
  String get registrationCompletedSuccessfully;

  /// No description provided for @registrationFailed.
  ///
  /// In en, this message translates to:
  /// **'Registration failed'**
  String get registrationFailed;

  /// No description provided for @remainingBudget.
  ///
  /// In en, this message translates to:
  /// **'Remaining Budget'**
  String get remainingBudget;

  /// No description provided for @reports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reports;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get resendCode;

  /// No description provided for @resendCodeIn.
  ///
  /// In en, this message translates to:
  /// **'Resend code in'**
  String get resendCodeIn;

  /// No description provided for @resendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend in {time}'**
  String resendIn(Object time);

  /// No description provided for @resending.
  ///
  /// In en, this message translates to:
  /// **'Resending...'**
  String get resending;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @resetPasscode.
  ///
  /// In en, this message translates to:
  /// **'Reset Passcode'**
  String get resetPasscode;

  /// No description provided for @resetPasscodeDescription.
  ///
  /// In en, this message translates to:
  /// **'A new verification code will be sent to your email.'**
  String get resetPasscodeDescription;

  /// No description provided for @salaryDeposit.
  ///
  /// In en, this message translates to:
  /// **'Salary Deposit'**
  String get salaryDeposit;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @save35.
  ///
  /// In en, this message translates to:
  /// **'Save 35%'**
  String get save35;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchTransactions.
  ///
  /// In en, this message translates to:
  /// **'Search transactions...'**
  String get searchTransactions;

  /// No description provided for @seconds.
  ///
  /// In en, this message translates to:
  /// **'seconds'**
  String get seconds;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get seeAll;

  /// No description provided for @selectCategory.
  ///
  /// In en, this message translates to:
  /// **'Select category'**
  String get selectCategory;

  /// No description provided for @selectCurrency.
  ///
  /// In en, this message translates to:
  /// **'Select Currency'**
  String get selectCurrency;

  /// No description provided for @selectCurrencyDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the currency you want to use in your wallet'**
  String get selectCurrencyDescription;

  /// No description provided for @selectCurrencyWarning.
  ///
  /// In en, this message translates to:
  /// **'Please select a currency'**
  String get selectCurrencyWarning;

  /// No description provided for @selectDisplayTheme.
  ///
  /// In en, this message translates to:
  /// **'Select display theme'**
  String get selectDisplayTheme;

  /// No description provided for @selectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select Language'**
  String get selectLanguage;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @sendVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Send verification code'**
  String get sendVerificationCode;

  /// No description provided for @sendingVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Sending verification code...'**
  String get sendingVerificationCode;

  /// No description provided for @setMonthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'Set Monthly Budget'**
  String get setMonthlyBudget;

  /// No description provided for @setPasscodeDescription.
  ///
  /// In en, this message translates to:
  /// **'Set a passcode for your account. You will be able to log in with this passcode.'**
  String get setPasscodeDescription;

  /// No description provided for @setPasscodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a passcode'**
  String get setPasscodeTitle;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @signWithFaceIDFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Sign with Face ID/Fingerprint'**
  String get signWithFaceIDFingerprint;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get somethingWentWrong;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @subscribeNow.
  ///
  /// In en, this message translates to:
  /// **'Subscribe Now'**
  String get subscribeNow;

  /// No description provided for @subscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subscription;

  /// No description provided for @spendingInsights.
  ///
  /// In en, this message translates to:
  /// **'Spending Insights'**
  String get spendingInsights;

  /// No description provided for @spendingOverview.
  ///
  /// In en, this message translates to:
  /// **'Spending Overview'**
  String get spendingOverview;

  /// No description provided for @spent.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get spent;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @termsConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms & Conditions'**
  String get termsConditions;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get thisMonth;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @topCategories.
  ///
  /// In en, this message translates to:
  /// **'Top Categories'**
  String get topCategories;

  /// No description provided for @topSpendingCategories.
  ///
  /// In en, this message translates to:
  /// **'Top Spending Categories'**
  String get topSpendingCategories;

  /// No description provided for @totalBalance.
  ///
  /// In en, this message translates to:
  /// **'Total Balance'**
  String get totalBalance;

  /// No description provided for @totalExpenses.
  ///
  /// In en, this message translates to:
  /// **'Total Expenses'**
  String get totalExpenses;

  /// No description provided for @totalIncome.
  ///
  /// In en, this message translates to:
  /// **'Total Income'**
  String get totalIncome;

  /// No description provided for @trackDescription.
  ///
  /// In en, this message translates to:
  /// **'Record all your expenses and income in one place with full details'**
  String get trackDescription;

  /// No description provided for @trackEveryMove.
  ///
  /// In en, this message translates to:
  /// **'Track Every Move'**
  String get trackEveryMove;

  /// No description provided for @trackSpendingHabits.
  ///
  /// In en, this message translates to:
  /// **'Track your spending habits'**
  String get trackSpendingHabits;

  /// No description provided for @transactionDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted successfully!'**
  String get transactionDeletedSuccess;

  /// No description provided for @transactionUpdatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transaction updated successfully!'**
  String get transactionUpdatedSuccess;

  /// No description provided for @transactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactions;

  /// No description provided for @transactionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} transaction'**
  String transactionsCount(Object count);

  /// No description provided for @transactionsCount_plural.
  ///
  /// In en, this message translates to:
  /// **'{count} transactions'**
  String transactionsCount_plural(Object count);

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get tryAgain;

  /// No description provided for @tryAdjustingYourSearch.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search'**
  String get tryAdjustingYourSearch;

  /// No description provided for @tryReducingExpenses.
  ///
  /// In en, this message translates to:
  /// **'Try reducing entertainment and dining expenses.'**
  String get tryReducingExpenses;

  /// No description provided for @underBudget.
  ///
  /// In en, this message translates to:
  /// **'Under Budget'**
  String get underBudget;

  /// No description provided for @update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update;

  /// No description provided for @updateYour6DigitPasscode.
  ///
  /// In en, this message translates to:
  /// **'Update your 6-digit passcode'**
  String get updateYour6DigitPasscode;

  /// No description provided for @updateYourPersonalInformation.
  ///
  /// In en, this message translates to:
  /// **'Update your personal information'**
  String get updateYourPersonalInformation;

  /// No description provided for @useBiometricAuthentication.
  ///
  /// In en, this message translates to:
  /// **'Use biometric authentication'**
  String get useBiometricAuthentication;

  /// No description provided for @useBiometricQuestion.
  ///
  /// In en, this message translates to:
  /// **'Use {biometricName}?'**
  String useBiometricQuestion(Object biometricName);

  /// No description provided for @user.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// No description provided for @userEmail.
  ///
  /// In en, this message translates to:
  /// **'john.doe@email.com'**
  String get userEmail;

  /// No description provided for @userName.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get userName;

  /// No description provided for @userNotFound.
  ///
  /// In en, this message translates to:
  /// **'User not found'**
  String get userNotFound;

  /// No description provided for @usernameOrEmail.
  ///
  /// In en, this message translates to:
  /// **'Username or email'**
  String get usernameOrEmail;

  /// No description provided for @verificationCodeResentTo.
  ///
  /// In en, this message translates to:
  /// **'Verification code resent to {email}'**
  String verificationCodeResentTo(Object email);

  /// No description provided for @verificationCodeSent.
  ///
  /// In en, this message translates to:
  /// **'Verification code sent to {email}'**
  String verificationCodeSent(Object email);

  /// No description provided for @verifyCodeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to verify the code'**
  String get verifyCodeFailed;

  /// No description provided for @verifyItsYouBeforeChangingEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify it\'s you before changing your email'**
  String get verifyItsYouBeforeChangingEmail;

  /// No description provided for @verifyNewEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify new email'**
  String get verifyNewEmail;

  /// No description provided for @verifyNewEmailDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code sent to your new email'**
  String get verifyNewEmailDescription;

  /// No description provided for @verifyYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get verifyYourEmail;

  /// No description provided for @voiceAnalysisFailed.
  ///
  /// In en, this message translates to:
  /// **'Voice analysis failed'**
  String get voiceAnalysisFailed;

  /// No description provided for @vsLastMonth.
  ///
  /// In en, this message translates to:
  /// **'vs Last Month'**
  String get vsLastMonth;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Mahfazti'**
  String get welcome;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back,'**
  String get welcomeBack;

  /// No description provided for @welcomeDescription.
  ///
  /// In en, this message translates to:
  /// **'Your personal app for managing expenses and savings easily and flexibly'**
  String get welcomeDescription;

  /// No description provided for @whatIsYourEmail.
  ///
  /// In en, this message translates to:
  /// **'What is your email?'**
  String get whatIsYourEmail;

  /// No description provided for @withdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw;

  /// No description provided for @withdrawalAddedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal added successfully!'**
  String get withdrawalAddedSuccess;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @noInternet.
  ///
  /// In en, this message translates to:
  /// **'No Internet Connection'**
  String get noInternet;

  /// No description provided for @checkInternet.
  ///
  /// In en, this message translates to:
  /// **'Please check your internet connection and try again.'**
  String get checkInternet;

  /// No description provided for @serverError.
  ///
  /// In en, this message translates to:
  /// **'Server Error'**
  String get serverError;

  /// No description provided for @serverErrorDesc.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our end. Please try again later.'**
  String get serverErrorDesc;

  /// No description provided for @errorOccurred.
  ///
  /// In en, this message translates to:
  /// **'An Error Occurred'**
  String get errorOccurred;

  /// No description provided for @wallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get wallet;

  /// No description provided for @insights.
  ///
  /// In en, this message translates to:
  /// **'INSIGHTS'**
  String get insights;

  /// No description provided for @orContinueWith.
  ///
  /// In en, this message translates to:
  /// **'or continue with'**
  String get orContinueWith;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @continueWithFacebook.
  ///
  /// In en, this message translates to:
  /// **'Continue with Facebook'**
  String get continueWithFacebook;

  /// No description provided for @signInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back! Please enter your details to sign in.'**
  String get signInSubtitle;

  /// No description provided for @signUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create an account to start managing your money easily.'**
  String get signUpSubtitle;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPasswordTitle;

  /// No description provided for @resetPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address to receive a recovery code.'**
  String get resetPasswordSubtitle;

  /// No description provided for @enterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter New Password'**
  String get enterNewPassword;

  /// No description provided for @setNewPasswordDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose a strong password with at least 8 characters.'**
  String get setNewPasswordDescription;

  /// No description provided for @passwordResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password reset successfully! Please sign in.'**
  String get passwordResetSuccess;

  /// No description provided for @stepEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get stepEmail;

  /// No description provided for @stepOtp.
  ///
  /// In en, this message translates to:
  /// **'Verification'**
  String get stepOtp;

  /// No description provided for @stepProfile.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get stepProfile;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change Email'**
  String get changeEmail;

  /// No description provided for @passwordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get passwordMinLength;

  /// No description provided for @fullNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Full name is required'**
  String get fullNameRequired;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get emailRequired;

  /// No description provided for @validEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get validEmailRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get passwordRequired;

  /// No description provided for @digitCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the 6-digit code'**
  String get digitCodeRequired;

  /// No description provided for @appLock.
  ///
  /// In en, this message translates to:
  /// **'App Lock'**
  String get appLock;

  /// No description provided for @appLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protect with biometric or device lock'**
  String get appLockSubtitle;

  /// No description provided for @appLockDeviceNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Device lock is not supported or set up on this device'**
  String get appLockDeviceNotSupported;

  /// No description provided for @appLockPrompt.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to access Mahfazti'**
  String get appLockPrompt;

  /// No description provided for @appLockUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get appLockUnlock;

  /// No description provided for @appLockLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Mahfazti is Locked'**
  String get appLockLockedTitle;

  /// No description provided for @appLockLockedMessage.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to access your wallet and transactions'**
  String get appLockLockedMessage;

  /// No description provided for @budgets.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get budgets;

  /// No description provided for @subscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get subscriptions;

  /// No description provided for @userProfile.
  ///
  /// In en, this message translates to:
  /// **'User Profile'**
  String get userProfile;

  /// No description provided for @nameTooShort.
  ///
  /// In en, this message translates to:
  /// **'Name is too short'**
  String get nameTooShort;

  /// No description provided for @accountDetails.
  ///
  /// In en, this message translates to:
  /// **'Account Details'**
  String get accountDetails;

  /// No description provided for @emailCannotBeChanged.
  ///
  /// In en, this message translates to:
  /// **'Email is linked to your account for security and cannot be changed.'**
  String get emailCannotBeChanged;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please log in again.'**
  String get sessionExpired;

  /// No description provided for @listening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get listening;

  /// No description provided for @voice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get voice;

  /// No description provided for @serverConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to server'**
  String get serverConnectionFailed;

  /// No description provided for @allAccounts.
  ///
  /// In en, this message translates to:
  /// **'All Accounts'**
  String get allAccounts;

  /// No description provided for @banqueMisr.
  ///
  /// In en, this message translates to:
  /// **'Banque Misr'**
  String get banqueMisr;

  /// No description provided for @cashWallet.
  ///
  /// In en, this message translates to:
  /// **'Cash Wallet'**
  String get cashWallet;

  /// No description provided for @cash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// No description provided for @vodafoneCash.
  ///
  /// In en, this message translates to:
  /// **'Vodafone Cash'**
  String get vodafoneCash;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @oneHourAgo.
  ///
  /// In en, this message translates to:
  /// **'1h ago'**
  String get oneHourAgo;

  /// No description provided for @twoHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'2h ago'**
  String get twoHoursAgo;

  /// No description provided for @twoDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'2d ago'**
  String get twoDaysAgo;

  /// No description provided for @oneMonthAgo.
  ///
  /// In en, this message translates to:
  /// **'1mo ago'**
  String get oneMonthAgo;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @lastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last Month'**
  String get lastMonth;

  /// No description provided for @byMonth.
  ///
  /// In en, this message translates to:
  /// **'By Month...'**
  String get byMonth;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @selectDateRange.
  ///
  /// In en, this message translates to:
  /// **'Select date range'**
  String get selectDateRange;

  /// No description provided for @switchWallet.
  ///
  /// In en, this message translates to:
  /// **'Switch wallet'**
  String get switchWallet;

  /// No description provided for @switchAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get switchAccount;

  /// No description provided for @receipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receipt;

  /// No description provided for @aiReceiptScanner.
  ///
  /// In en, this message translates to:
  /// **'AI Receipt Scanner'**
  String get aiReceiptScanner;

  /// No description provided for @aiReceiptScannerDesc.
  ///
  /// In en, this message translates to:
  /// **'Scan or upload any paper receipt, and AI will automatically extract amount, date, and category!'**
  String get aiReceiptScannerDesc;

  /// No description provided for @manual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manual;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @aiCameraComingSoon.
  ///
  /// In en, this message translates to:
  /// **'AI Camera OCR will be available soon!'**
  String get aiCameraComingSoon;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @daysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String daysCount(Object count);

  /// No description provided for @selectMonth.
  ///
  /// In en, this message translates to:
  /// **'Select Month'**
  String get selectMonth;

  /// No description provided for @myWallets.
  ///
  /// In en, this message translates to:
  /// **'My Wallets'**
  String get myWallets;

  /// No description provided for @main.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get main;

  /// No description provided for @tapToManageWallets.
  ///
  /// In en, this message translates to:
  /// **'Tap to manage wallets'**
  String get tapToManageWallets;

  /// No description provided for @manageWallets.
  ///
  /// In en, this message translates to:
  /// **'Manage wallets'**
  String get manageWallets;

  /// No description provided for @autoTrackSpendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Track spending automatically'**
  String get autoTrackSpendingTitle;

  /// No description provided for @autoTrackSpendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log your purchases and transactions automatically from bank SMS and notifications accurately.'**
  String get autoTrackSpendingSubtitle;

  /// No description provided for @setUpNow.
  ///
  /// In en, this message translates to:
  /// **'Set Up'**
  String get setUpNow;

  /// No description provided for @autoSyncComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Automatic sync will be available soon! 🚀'**
  String get autoSyncComingSoon;

  /// No description provided for @addSalaryIncomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Add your salary & income'**
  String get addSalaryIncomeTitle;

  /// No description provided for @addSalaryIncomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set the date of your monthly income to forecast cash flow and plan your savings early.'**
  String get addSalaryIncomeSubtitle;

  /// No description provided for @addSalary.
  ///
  /// In en, this message translates to:
  /// **'Add Salary'**
  String get addSalary;

  /// No description provided for @organizeAccountsTitle.
  ///
  /// In en, this message translates to:
  /// **'Organize your accounts'**
  String get organizeAccountsTitle;

  /// No description provided for @organizeAccountsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Combine your bank cards, e-wallets, and cash in one place to monitor your total wealth in real time.'**
  String get organizeAccountsSubtitle;

  /// No description provided for @addAccount.
  ///
  /// In en, this message translates to:
  /// **'Add Account'**
  String get addAccount;

  /// No description provided for @setMonthlyBudgetPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly budget'**
  String get setMonthlyBudgetPromptTitle;

  /// No description provided for @setMonthlyBudgetPromptSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly spending limit and track how much is left.'**
  String get setMonthlyBudgetPromptSubtitle;

  /// No description provided for @getStartedRecordTxTitle.
  ///
  /// In en, this message translates to:
  /// **'Record a transaction'**
  String get getStartedRecordTxTitle;

  /// No description provided for @getStartedRecordTxSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log your first expense or income to start tracking your balance.'**
  String get getStartedRecordTxSubtitle;

  /// No description provided for @getStartedRecordTxAction.
  ///
  /// In en, this message translates to:
  /// **'Add transaction'**
  String get getStartedRecordTxAction;

  /// No description provided for @getStartedExploreInsightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Explore your insights'**
  String get getStartedExploreInsightsTitle;

  /// No description provided for @getStartedExploreInsightsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See where your money goes with clear spending breakdowns.'**
  String get getStartedExploreInsightsSubtitle;

  /// No description provided for @getStartedExploreInsightsAction.
  ///
  /// In en, this message translates to:
  /// **'View insights'**
  String get getStartedExploreInsightsAction;

  /// No description provided for @createBudget.
  ///
  /// In en, this message translates to:
  /// **'Create Budget'**
  String get createBudget;

  /// No description provided for @budgetAlertsComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon: Smart budgets & alerts 🎯'**
  String get budgetAlertsComingSoon;

  /// No description provided for @tapToSetMonthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'Tap to set monthly budget'**
  String get tapToSetMonthlyBudget;

  /// No description provided for @setBudget.
  ///
  /// In en, this message translates to:
  /// **'Set Budget'**
  String get setBudget;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @overLimit.
  ///
  /// In en, this message translates to:
  /// **'Over limit'**
  String get overLimit;

  /// No description provided for @walletsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} wallets'**
  String walletsCount(Object count);

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @balanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get balanced;

  /// No description provided for @balancedSpending.
  ///
  /// In en, this message translates to:
  /// **'Balanced spending'**
  String get balancedSpending;

  /// No description provided for @viewCategories.
  ///
  /// In en, this message translates to:
  /// **'View categories'**
  String get viewCategories;

  /// No description provided for @cashFlow.
  ///
  /// In en, this message translates to:
  /// **'Cash Flow'**
  String get cashFlow;

  /// No description provided for @savedPercent.
  ///
  /// In en, this message translates to:
  /// **'+{percent}% saved'**
  String savedPercent(Object percent);

  /// No description provided for @deficit.
  ///
  /// In en, this message translates to:
  /// **'-Deficit'**
  String get deficit;

  /// No description provided for @positiveFlowMonth.
  ///
  /// In en, this message translates to:
  /// **'Liquidity surplus this month'**
  String get positiveFlowMonth;

  /// No description provided for @negativeFlowMonth.
  ///
  /// In en, this message translates to:
  /// **'Deficit in monthly cash flow'**
  String get negativeFlowMonth;

  /// No description provided for @incoming.
  ///
  /// In en, this message translates to:
  /// **'In'**
  String get incoming;

  /// No description provided for @outgoing.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get outgoing;

  /// No description provided for @dueToday.
  ///
  /// In en, this message translates to:
  /// **'Today!'**
  String get dueToday;

  /// No description provided for @dueTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get dueTomorrow;

  /// No description provided for @dueInDays.
  ///
  /// In en, this message translates to:
  /// **'Due in {days} days'**
  String dueInDays(int days);

  /// No description provided for @renewalDayNotice.
  ///
  /// In en, this message translates to:
  /// **'Due on day {day} • out of {count} subscriptions'**
  String renewalDayNotice(Object count, Object day);

  /// No description provided for @billsAndSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Bills & Subscriptions'**
  String get billsAndSubscriptions;

  /// No description provided for @noUpcomingBills.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bills due'**
  String get noUpcomingBills;

  /// No description provided for @financialInsights.
  ///
  /// In en, this message translates to:
  /// **'Financial Insights'**
  String get financialInsights;

  /// No description provided for @fullAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Full analytics'**
  String get fullAnalytics;

  /// No description provided for @tapToAddFirstExpense.
  ///
  /// In en, this message translates to:
  /// **'Tap + or use voice to add your first expense'**
  String get tapToAddFirstExpense;

  /// No description provided for @cannotTransferSameAccount.
  ///
  /// In en, this message translates to:
  /// **'Cannot transfer to the same account'**
  String get cannotTransferSameAccount;

  /// No description provided for @transferSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transfer completed successfully 🚀'**
  String get transferSuccess;

  /// No description provided for @newTransaction.
  ///
  /// In en, this message translates to:
  /// **'New Transaction'**
  String get newTransaction;

  /// No description provided for @transferFrom.
  ///
  /// In en, this message translates to:
  /// **'Transfer From'**
  String get transferFrom;

  /// No description provided for @fromWallet.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromWallet;

  /// No description provided for @transferTo.
  ///
  /// In en, this message translates to:
  /// **'Transfer To'**
  String get transferTo;

  /// No description provided for @toWallet.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toWallet;

  /// No description provided for @selectWalletAccount.
  ///
  /// In en, this message translates to:
  /// **'Select Wallet / Account'**
  String get selectWalletAccount;

  /// No description provided for @walletAccount.
  ///
  /// In en, this message translates to:
  /// **'Wallet / Account'**
  String get walletAccount;

  /// No description provided for @noteDescriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Note / Description (optional)...'**
  String get noteDescriptionOptional;

  /// No description provided for @confirmTransfer.
  ///
  /// In en, this message translates to:
  /// **'Confirm Transfer'**
  String get confirmTransfer;

  /// No description provided for @bankAccount.
  ///
  /// In en, this message translates to:
  /// **'Bank Account'**
  String get bankAccount;

  /// No description provided for @cashWalletType.
  ///
  /// In en, this message translates to:
  /// **'Cash Wallet'**
  String get cashWalletType;

  /// No description provided for @eWalletType.
  ///
  /// In en, this message translates to:
  /// **'E-Wallet'**
  String get eWalletType;

  /// No description provided for @savingsVaultType.
  ///
  /// In en, this message translates to:
  /// **'Savings Vault'**
  String get savingsVaultType;

  /// No description provided for @addNewAccount.
  ///
  /// In en, this message translates to:
  /// **'Add New Account'**
  String get addNewAccount;

  /// No description provided for @accountNameHint.
  ///
  /// In en, this message translates to:
  /// **'Account Name (e.g. Banque Misr)'**
  String get accountNameHint;

  /// No description provided for @initialBalance.
  ///
  /// In en, this message translates to:
  /// **'Initial Balance'**
  String get initialBalance;

  /// No description provided for @accountType.
  ///
  /// In en, this message translates to:
  /// **'Account Type'**
  String get accountType;

  /// No description provided for @pleaseEnterAccountName.
  ///
  /// In en, this message translates to:
  /// **'Please enter account name'**
  String get pleaseEnterAccountName;

  /// No description provided for @accountAddedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Account added successfully 💳'**
  String get accountAddedSuccess;

  /// No description provided for @saveAccount.
  ///
  /// In en, this message translates to:
  /// **'Save Account'**
  String get saveAccount;

  /// No description provided for @selectActiveWallet.
  ///
  /// In en, this message translates to:
  /// **'Select Active Wallet'**
  String get selectActiveWallet;

  /// No description provided for @manageAccounts.
  ///
  /// In en, this message translates to:
  /// **'Manage Accounts'**
  String get manageAccounts;

  /// No description provided for @manageAccountsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your cash, bank, and digital wallets'**
  String get manageAccountsSubtitle;

  /// No description provided for @mainAcc.
  ///
  /// In en, this message translates to:
  /// **'Main Acc'**
  String get mainAcc;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @setAsMainSuccess.
  ///
  /// In en, this message translates to:
  /// **'{name} set as main account ⭐'**
  String setAsMainSuccess(Object name);

  /// No description provided for @setAsMain.
  ///
  /// In en, this message translates to:
  /// **'Set as Main'**
  String get setAsMain;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selected;

  /// No description provided for @selectAction.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get selectAction;

  /// No description provided for @setMonthlyBudgetSpending.
  ///
  /// In en, this message translates to:
  /// **'Set your spending target for this month'**
  String get setMonthlyBudgetSpending;

  /// No description provided for @pleaseEnterValidAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid amount'**
  String get pleaseEnterValidAmount;

  /// No description provided for @saveBudget.
  ///
  /// In en, this message translates to:
  /// **'Save Budget'**
  String get saveBudget;

  /// No description provided for @monthlyBudgetRemoved.
  ///
  /// In en, this message translates to:
  /// **'Monthly budget removed'**
  String get monthlyBudgetRemoved;

  /// No description provided for @removeMonthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'Remove Monthly Budget'**
  String get removeMonthlyBudget;

  /// No description provided for @budgetForCategory.
  ///
  /// In en, this message translates to:
  /// **'Budget for {name}'**
  String budgetForCategory(Object name);

  /// No description provided for @setCategorySpendingLimit.
  ///
  /// In en, this message translates to:
  /// **'Set spending limit for this category'**
  String get setCategorySpendingLimit;

  /// No description provided for @categoryBudgetUpdated.
  ///
  /// In en, this message translates to:
  /// **'Category budget updated'**
  String get categoryBudgetUpdated;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New Category'**
  String get newCategory;

  /// No description provided for @addNewCategorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a new category with a budget limit'**
  String get addNewCategorySubtitle;

  /// No description provided for @setOrEditOverallMonthlyLimit.
  ///
  /// In en, this message translates to:
  /// **'Set or edit overall monthly limit'**
  String get setOrEditOverallMonthlyLimit;

  /// No description provided for @addCategoryToTrackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a new category to track its spending & budget'**
  String get addCategoryToTrackSubtitle;

  /// No description provided for @categoryName.
  ///
  /// In en, this message translates to:
  /// **'Category Name'**
  String get categoryName;

  /// No description provided for @categoryNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Subscriptions, Transport'**
  String get categoryNameHint;

  /// No description provided for @budgetLimitOptional.
  ///
  /// In en, this message translates to:
  /// **'Budget Limit (optional)'**
  String get budgetLimitOptional;

  /// No description provided for @pleaseEnterCategoryName.
  ///
  /// In en, this message translates to:
  /// **'Please enter category name'**
  String get pleaseEnterCategoryName;

  /// No description provided for @categoryAddedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Category added successfully'**
  String get categoryAddedSuccess;

  /// No description provided for @addCategory.
  ///
  /// In en, this message translates to:
  /// **'Add Category'**
  String get addCategory;

  /// No description provided for @deleteCategory.
  ///
  /// In en, this message translates to:
  /// **'Delete Category'**
  String get deleteCategory;

  /// No description provided for @confirmDeleteCategory.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete category \"{name}\" from budget?'**
  String confirmDeleteCategory(Object name);

  /// No description provided for @categoryDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Category deleted successfully'**
  String get categoryDeletedSuccess;

  /// No description provided for @currentLimitAmount.
  ///
  /// In en, this message translates to:
  /// **'Current limit: {amount}'**
  String currentLimitAmount(Object amount);

  /// No description provided for @noLimitSet.
  ///
  /// In en, this message translates to:
  /// **'No limit set'**
  String get noLimitSet;

  /// No description provided for @editBudget.
  ///
  /// In en, this message translates to:
  /// **'Edit Budget'**
  String get editBudget;

  /// No description provided for @monthlySpendingBudget.
  ///
  /// In en, this message translates to:
  /// **'Monthly Spending Budget'**
  String get monthlySpendingBudget;

  /// No description provided for @ofMonthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'of {amount}'**
  String ofMonthlyBudget(Object amount);

  /// No description provided for @overBudgetExclamation.
  ///
  /// In en, this message translates to:
  /// **'Over budget!'**
  String get overBudgetExclamation;

  /// No description provided for @dailySafeSpend.
  ///
  /// In en, this message translates to:
  /// **'Daily Safe Spend'**
  String get dailySafeSpend;

  /// No description provided for @day.
  ///
  /// In en, this message translates to:
  /// **'day'**
  String get day;

  /// No description provided for @totalSpentThisMonth.
  ///
  /// In en, this message translates to:
  /// **'total spent this month'**
  String get totalSpentThisMonth;

  /// No description provided for @setLimitToTrackSafeSpend.
  ///
  /// In en, this message translates to:
  /// **'Set a limit to track remaining & safe spend'**
  String get setLimitToTrackSafeSpend;

  /// No description provided for @categoryBudgets.
  ///
  /// In en, this message translates to:
  /// **'Category Budgets'**
  String get categoryBudgets;

  /// No description provided for @tapToEdit.
  ///
  /// In en, this message translates to:
  /// **'Tap to edit'**
  String get tapToEdit;

  /// No description provided for @spentAmount.
  ///
  /// In en, this message translates to:
  /// **'Spent {amount}'**
  String spentAmount(Object amount);

  /// No description provided for @limitAmount.
  ///
  /// In en, this message translates to:
  /// **'Limit: {amount}'**
  String limitAmount(Object amount);

  /// No description provided for @limitNotSet.
  ///
  /// In en, this message translates to:
  /// **'Limit: Not set'**
  String get limitNotSet;

  /// No description provided for @subscriptionsAndBills.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions & Bills'**
  String get subscriptionsAndBills;

  /// No description provided for @newSubscription.
  ///
  /// In en, this message translates to:
  /// **'New Subscription'**
  String get newSubscription;

  /// No description provided for @trackRecurringBillsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Easily track your recurring bills & subs'**
  String get trackRecurringBillsSubtitle;

  /// No description provided for @subscriptionTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Title (e.g. Netflix)'**
  String get subscriptionTitleHint;

  /// No description provided for @subscriptionDayHint.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get subscriptionDayHint;

  /// No description provided for @ofMonthSuffix.
  ///
  /// In en, this message translates to:
  /// **'of mo'**
  String get ofMonthSuffix;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @yearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get yearly;

  /// No description provided for @pleaseEnterSubscriptionTitleAndAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter title and amount'**
  String get pleaseEnterSubscriptionTitleAndAmount;

  /// No description provided for @subscriptionAddedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subscription added successfully'**
  String get subscriptionAddedSuccess;

  /// No description provided for @saveSubscription.
  ///
  /// In en, this message translates to:
  /// **'Save Subscription'**
  String get saveSubscription;

  /// No description provided for @deleteSubscription.
  ///
  /// In en, this message translates to:
  /// **'Delete Subscription'**
  String get deleteSubscription;

  /// No description provided for @subscriptionDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subscription deleted'**
  String get subscriptionDeletedSuccess;

  /// No description provided for @monthlyRecurringCosts.
  ///
  /// In en, this message translates to:
  /// **'Monthly Recurring Costs'**
  String get monthlyRecurringCosts;

  /// No description provided for @activeSubscriptionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String activeSubscriptionsCount(Object count);

  /// No description provided for @perMonth.
  ///
  /// In en, this message translates to:
  /// **'/ month'**
  String get perMonth;

  /// No description provided for @perYear.
  ///
  /// In en, this message translates to:
  /// **'/ year'**
  String get perYear;

  /// No description provided for @nextDueBill.
  ///
  /// In en, this message translates to:
  /// **'Next due: {title}'**
  String nextDueBill(Object title);

  /// No description provided for @dueTodayExclamation.
  ///
  /// In en, this message translates to:
  /// **'Due today!'**
  String get dueTodayExclamation;

  /// No description provided for @dueInDaysWithDay.
  ///
  /// In en, this message translates to:
  /// **'In {days} days (day {day} of mo)'**
  String dueInDaysWithDay(Object day, Object days);

  /// No description provided for @activeSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Active Subscriptions'**
  String get activeSubscriptions;

  /// No description provided for @addNewSubscriptionAction.
  ///
  /// In en, this message translates to:
  /// **'+ Add new'**
  String get addNewSubscriptionAction;

  /// No description provided for @dayOfMonthFormatted.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of month'**
  String dayOfMonthFormatted(Object day);

  /// No description provided for @weInternet.
  ///
  /// In en, this message translates to:
  /// **'WE Internet'**
  String get weInternet;

  /// No description provided for @gym.
  ///
  /// In en, this message translates to:
  /// **'Gym'**
  String get gym;

  /// No description provided for @budgetUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Budget updated successfully'**
  String get budgetUpdatedSuccessfully;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @customRangeDots.
  ///
  /// In en, this message translates to:
  /// **'Custom Range...'**
  String get customRangeDots;

  /// No description provided for @setAction.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get setAction;

  /// No description provided for @inDaysFormatted.
  ///
  /// In en, this message translates to:
  /// **'In {days} days'**
  String inDaysFormatted(Object days);

  /// No description provided for @yrUnit.
  ///
  /// In en, this message translates to:
  /// **'yr'**
  String get yrUnit;

  /// No description provided for @moUnit.
  ///
  /// In en, this message translates to:
  /// **'mo'**
  String get moUnit;

  /// No description provided for @selectWalletOrAccount.
  ///
  /// In en, this message translates to:
  /// **'Select Wallet / Account'**
  String get selectWalletOrAccount;

  /// No description provided for @walletOrAccount.
  ///
  /// In en, this message translates to:
  /// **'Wallet / Account'**
  String get walletOrAccount;

  /// No description provided for @noteOrDescriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Note / Description (optional)...'**
  String get noteOrDescriptionOptional;

  /// No description provided for @selectActionKey.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get selectActionKey;

  /// No description provided for @addNewAccountOrWallet.
  ///
  /// In en, this message translates to:
  /// **'Add New Account'**
  String get addNewAccountOrWallet;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get viewAll;

  /// No description provided for @remainingMonth.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remainingMonth;

  /// No description provided for @perDay.
  ///
  /// In en, this message translates to:
  /// **'/ day'**
  String get perDay;

  /// No description provided for @daysCountInParens.
  ///
  /// In en, this message translates to:
  /// **'({count} days)'**
  String daysCountInParens(Object count);

  /// No description provided for @dueDayWithBillsCount.
  ///
  /// In en, this message translates to:
  /// **'Due day {day} • {count} bills'**
  String dueDayWithBillsCount(Object count, Object day);

  /// No description provided for @minutesAgoPlural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1m ago} other{{count}m ago}}'**
  String minutesAgoPlural(num count);

  /// No description provided for @hoursAgoPlural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1h ago} =2{2h ago} other{{count}h ago}}'**
  String hoursAgoPlural(num count);

  /// No description provided for @daysAgoPlural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1d ago} =2{2d ago} other{{count}d ago}}'**
  String daysAgoPlural(num count);

  /// No description provided for @manageCategories.
  ///
  /// In en, this message translates to:
  /// **'Manage Categories'**
  String get manageCategories;

  /// No description provided for @manageCategoriesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View and manage expense categories'**
  String get manageCategoriesSubtitle;

  /// No description provided for @categoryExpensesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 expenses} =1{1 expense} other{{count} expenses}}'**
  String categoryExpensesCount(num count);

  /// No description provided for @searchCategories.
  ///
  /// In en, this message translates to:
  /// **'Search categories...'**
  String get searchCategories;

  /// No description provided for @noCategoriesFound.
  ///
  /// In en, this message translates to:
  /// **'No categories found'**
  String get noCategoriesFound;

  /// No description provided for @restorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore Purchases'**
  String get restorePurchases;

  /// No description provided for @restoringPurchases.
  ///
  /// In en, this message translates to:
  /// **'Restoring purchases...'**
  String get restoringPurchases;

  /// No description provided for @subscriptionSuccess.
  ///
  /// In en, this message translates to:
  /// **'Subscription activated successfully! Welcome to Mahfazti Pro.'**
  String get subscriptionSuccess;

  /// No description provided for @subscriptionFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase failed or was canceled.'**
  String get subscriptionFailed;

  /// No description provided for @noPurchasesToRestore.
  ///
  /// In en, this message translates to:
  /// **'No active purchases found to restore.'**
  String get noPurchasesToRestore;

  /// No description provided for @upgradeToPro.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro'**
  String get upgradeToPro;

  /// No description provided for @purchasing.
  ///
  /// In en, this message translates to:
  /// **'Processing purchase...'**
  String get purchasing;

  /// No description provided for @storeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'In-app purchases are not available at this moment.'**
  String get storeUnavailable;

  /// No description provided for @loadingPrices.
  ///
  /// In en, this message translates to:
  /// **'Loading store prices...'**
  String get loadingPrices;

  /// No description provided for @cancelSubscription.
  ///
  /// In en, this message translates to:
  /// **'Cancel Subscription'**
  String get cancelSubscription;

  /// No description provided for @subscriptionCanceled.
  ///
  /// In en, this message translates to:
  /// **'Subscription canceled successfully'**
  String get subscriptionCanceled;

  /// No description provided for @cancelSubscriptionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel your active subscription?'**
  String get cancelSubscriptionConfirm;

  /// No description provided for @selectFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'Select Financial Account'**
  String get selectFinancialAccount;

  /// No description provided for @editMetalCard.
  ///
  /// In en, this message translates to:
  /// **'Edit metal card'**
  String get editMetalCard;

  /// No description provided for @zeroBalance.
  ///
  /// In en, this message translates to:
  /// **'Zero balance'**
  String get zeroBalance;

  /// No description provided for @priceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Price unavailable'**
  String get priceUnavailable;

  /// No description provided for @costBasis.
  ///
  /// In en, this message translates to:
  /// **'Cost basis'**
  String get costBasis;

  /// No description provided for @livePrice.
  ///
  /// In en, this message translates to:
  /// **'Live price'**
  String get livePrice;

  /// No description provided for @cachedPrice.
  ///
  /// In en, this message translates to:
  /// **'Cached price'**
  String get cachedPrice;

  /// No description provided for @currentValue.
  ///
  /// In en, this message translates to:
  /// **'CURRENT VALUE'**
  String get currentValue;

  /// No description provided for @sincePurchase.
  ///
  /// In en, this message translates to:
  /// **'since purchase'**
  String get sincePurchase;

  /// No description provided for @valueOverTime.
  ///
  /// In en, this message translates to:
  /// **'VALUE OVER TIME'**
  String get valueOverTime;

  /// No description provided for @couldNotLoadValueHistory.
  ///
  /// In en, this message translates to:
  /// **'Could not load value history'**
  String get couldNotLoadValueHistory;

  /// No description provided for @notEnoughHistoryYet.
  ///
  /// In en, this message translates to:
  /// **'Not enough history yet'**
  String get notEnoughHistoryYet;

  /// No description provided for @yourHolding.
  ///
  /// In en, this message translates to:
  /// **'YOUR HOLDING'**
  String get yourHolding;

  /// No description provided for @marketPrice.
  ///
  /// In en, this message translates to:
  /// **'Market price'**
  String get marketPrice;

  /// No description provided for @noHoldingsRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No holdings recorded yet'**
  String get noHoldingsRecordedYet;

  /// No description provided for @grams.
  ///
  /// In en, this message translates to:
  /// **'grams'**
  String get grams;

  /// No description provided for @g.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get g;

  /// No description provided for @priceLive.
  ///
  /// In en, this message translates to:
  /// **'Price live'**
  String get priceLive;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @cached.
  ///
  /// In en, this message translates to:
  /// **'Cached'**
  String get cached;

  /// No description provided for @sincePurchase2.
  ///
  /// In en, this message translates to:
  /// **'Since purchase'**
  String get sincePurchase2;

  /// No description provided for @costBasisValuation.
  ///
  /// In en, this message translates to:
  /// **'Cost basis valuation'**
  String get costBasisValuation;

  /// No description provided for @unavailable2.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable2;

  /// No description provided for @marketPriceG.
  ///
  /// In en, this message translates to:
  /// **'MARKET PRICE / G'**
  String get marketPriceG;

  /// No description provided for @youPaidG.
  ///
  /// In en, this message translates to:
  /// **'YOU PAID / G'**
  String get youPaidG;

  /// No description provided for @noPurchases.
  ///
  /// In en, this message translates to:
  /// **'No purchases'**
  String get noPurchases;

  /// No description provided for @lastPurchase.
  ///
  /// In en, this message translates to:
  /// **'Last purchase'**
  String get lastPurchase;

  /// No description provided for @yourGold.
  ///
  /// In en, this message translates to:
  /// **'Your gold'**
  String get yourGold;

  /// No description provided for @yourSilver.
  ///
  /// In en, this message translates to:
  /// **'Your silver'**
  String get yourSilver;

  /// No description provided for @noMetalQuantitiesRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No metal quantities recorded yet'**
  String get noMetalQuantitiesRecordedYet;

  /// No description provided for @recentActivity.
  ///
  /// In en, this message translates to:
  /// **'RECENT ACTIVITY'**
  String get recentActivity;

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get showLess;

  /// No description provided for @seeAll2.
  ///
  /// In en, this message translates to:
  /// **'See all ›'**
  String get seeAll2;

  /// No description provided for @noActivityRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No activity recorded yet'**
  String get noActivityRecordedYet;

  /// No description provided for @buy.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get buy;

  /// No description provided for @sellGift.
  ///
  /// In en, this message translates to:
  /// **'Sell / gift'**
  String get sellGift;

  /// No description provided for @buyNewQuantity.
  ///
  /// In en, this message translates to:
  /// **'Buy New Quantity'**
  String get buyNewQuantity;

  /// No description provided for @karat.
  ///
  /// In en, this message translates to:
  /// **'Karat'**
  String get karat;

  /// No description provided for @weightInGrams.
  ///
  /// In en, this message translates to:
  /// **'Weight in Grams'**
  String get weightInGrams;

  /// No description provided for @eG105.
  ///
  /// In en, this message translates to:
  /// **'e.g. 10.5'**
  String get eG105;

  /// No description provided for @purchasePricePerGram.
  ///
  /// In en, this message translates to:
  /// **'Purchase Price per Gram'**
  String get purchasePricePerGram;

  /// No description provided for @enterThePricePaidOnThat.
  ///
  /// In en, this message translates to:
  /// **'Enter the price paid on that date'**
  String get enterThePricePaidOnThat;

  /// No description provided for @eG3800.
  ///
  /// In en, this message translates to:
  /// **'e.g. 3800'**
  String get eG3800;

  /// No description provided for @totalAmount.
  ///
  /// In en, this message translates to:
  /// **'Total Amount:'**
  String get totalAmount;

  /// No description provided for @fundingSource.
  ///
  /// In en, this message translates to:
  /// **'Funding Source'**
  String get fundingSource;

  /// No description provided for @notFromAnAccountIndependent.
  ///
  /// In en, this message translates to:
  /// **'Not from an account (Independent)'**
  String get notFromAnAccountIndependent;

  /// No description provided for @selectedAccount.
  ///
  /// In en, this message translates to:
  /// **'Selected Account'**
  String get selectedAccount;

  /// No description provided for @date2.
  ///
  /// In en, this message translates to:
  /// **'Date:'**
  String get date2;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @enterAValidWeight.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid weight'**
  String get enterAValidWeight;

  /// No description provided for @confirmPurchase.
  ///
  /// In en, this message translates to:
  /// **'Confirm Purchase'**
  String get confirmPurchase;

  /// No description provided for @noAvailableMetalToSell.
  ///
  /// In en, this message translates to:
  /// **'No available metal to sell'**
  String get noAvailableMetalToSell;

  /// No description provided for @sellDisposeMetal.
  ///
  /// In en, this message translates to:
  /// **'Sell / Dispose Metal'**
  String get sellDisposeMetal;

  /// No description provided for @selectKarat.
  ///
  /// In en, this message translates to:
  /// **'Select Karat'**
  String get selectKarat;

  /// No description provided for @weightToSellDispose.
  ///
  /// In en, this message translates to:
  /// **'Weight to Sell/Dispose'**
  String get weightToSellDispose;

  /// No description provided for @available.
  ///
  /// In en, this message translates to:
  /// **'Available:'**
  String get available;

  /// No description provided for @saleWithProceeds.
  ///
  /// In en, this message translates to:
  /// **'Sale with proceeds'**
  String get saleWithProceeds;

  /// No description provided for @givenAwayFree.
  ///
  /// In en, this message translates to:
  /// **'Given away (Free)'**
  String get givenAwayFree;

  /// No description provided for @actualAmountReceived.
  ///
  /// In en, this message translates to:
  /// **'Actual Amount Received'**
  String get actualAmountReceived;

  /// No description provided for @eG40000.
  ///
  /// In en, this message translates to:
  /// **'e.g. 40000'**
  String get eG40000;

  /// No description provided for @destinationFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'Destination Financial Account'**
  String get destinationFinancialAccount;

  /// No description provided for @notIntoAnAccountIndependent.
  ///
  /// In en, this message translates to:
  /// **'Not into an account (Independent)'**
  String get notIntoAnAccountIndependent;

  /// No description provided for @enterReceivedAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter received amount'**
  String get enterReceivedAmount;

  /// No description provided for @confirmOperation.
  ///
  /// In en, this message translates to:
  /// **'Confirm Operation'**
  String get confirmOperation;

  /// No description provided for @deleteOperation.
  ///
  /// In en, this message translates to:
  /// **'Delete Operation?'**
  String get deleteOperation;

  /// No description provided for @thisTransactionWillBeDeletedAnd.
  ///
  /// In en, this message translates to:
  /// **'This transaction will be deleted and linked balances will be adjusted.'**
  String get thisTransactionWillBeDeletedAnd;

  /// No description provided for @deleteOperation2.
  ///
  /// In en, this message translates to:
  /// **'Delete Operation'**
  String get deleteOperation2;

  /// No description provided for @deleteOperation3.
  ///
  /// In en, this message translates to:
  /// **'Delete Operation?'**
  String get deleteOperation3;

  /// No description provided for @britishPound.
  ///
  /// In en, this message translates to:
  /// **'British Pound'**
  String get britishPound;

  /// No description provided for @pleaseEnterCardName.
  ///
  /// In en, this message translates to:
  /// **'Please enter card name'**
  String get pleaseEnterCardName;

  /// No description provided for @pleaseEnterValidSellingPrice.
  ///
  /// In en, this message translates to:
  /// **'Please enter valid selling price'**
  String get pleaseEnterValidSellingPrice;

  /// No description provided for @changesSavedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Changes saved successfully'**
  String get changesSavedSuccessfully;

  /// No description provided for @name2.
  ///
  /// In en, this message translates to:
  /// **'Name *'**
  String get name2;

  /// No description provided for @cardName.
  ///
  /// In en, this message translates to:
  /// **'Card Name'**
  String get cardName;

  /// No description provided for @currency2.
  ///
  /// In en, this message translates to:
  /// **'Currency *'**
  String get currency2;

  /// No description provided for @weightGrams.
  ///
  /// In en, this message translates to:
  /// **'Weight (grams)'**
  String get weightGrams;

  /// No description provided for @boughtMoreOrSoldSomeAdd.
  ///
  /// In en, this message translates to:
  /// **'Bought more or sold some? Add a purchase from the asset screen — each one keeps its own price and date.'**
  String get boughtMoreOrSoldSomeAdd;

  /// No description provided for @karatPurity.
  ///
  /// In en, this message translates to:
  /// **'Karat (purity) *'**
  String get karatPurity;

  /// No description provided for @v21k21IsTheMostCommon.
  ///
  /// In en, this message translates to:
  /// **'21K (21 عيار) is the most common in Egypt.'**
  String get v21k21IsTheMostCommon;

  /// No description provided for @v925SilverIsTheMostCommon.
  ///
  /// In en, this message translates to:
  /// **'925 silver is the most common standard.'**
  String get v925SilverIsTheMostCommon;

  /// No description provided for @todaySPricePerGram.
  ///
  /// In en, this message translates to:
  /// **'Today\'s price per gram *'**
  String get todaySPricePerGram;

  /// No description provided for @updatePriceAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Update price automatically'**
  String get updatePriceAutomatically;

  /// No description provided for @usesTheLiveMarketPriceAnd.
  ///
  /// In en, this message translates to:
  /// **'Uses the live market price and refreshes on a schedule. Turn off to set your own price.'**
  String get usesTheLiveMarketPriceAnd;

  /// No description provided for @estimatedValue.
  ///
  /// In en, this message translates to:
  /// **'Estimated value'**
  String get estimatedValue;

  /// No description provided for @hideFromTotals.
  ///
  /// In en, this message translates to:
  /// **'Hide from totals'**
  String get hideFromTotals;

  /// No description provided for @excludeThisFromNetWorth.
  ///
  /// In en, this message translates to:
  /// **'Exclude this from net worth.'**
  String get excludeThisFromNetWorth;

  /// No description provided for @selectCurrency2.
  ///
  /// In en, this message translates to:
  /// **'Select currency'**
  String get selectCurrency2;

  /// No description provided for @searchCurrencies.
  ///
  /// In en, this message translates to:
  /// **'Search currencies'**
  String get searchCurrencies;

  /// No description provided for @areYouSureYouWantTo.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this metal card and all its transactions?'**
  String get areYouSureYouWantTo;

  /// No description provided for @confirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Confirm Delete'**
  String get confirmDelete;

  /// No description provided for @car.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get car;

  /// No description provided for @realEstate.
  ///
  /// In en, this message translates to:
  /// **'Real Estate'**
  String get realEstate;

  /// No description provided for @business.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get business;

  /// No description provided for @moneyMarketFund.
  ///
  /// In en, this message translates to:
  /// **'Money Market Fund'**
  String get moneyMarketFund;

  /// No description provided for @personalAsset.
  ///
  /// In en, this message translates to:
  /// **'Personal Asset'**
  String get personalAsset;

  /// No description provided for @hiddenFromWealth.
  ///
  /// In en, this message translates to:
  /// **'Hidden from Wealth'**
  String get hiddenFromWealth;

  /// No description provided for @assetSettings.
  ///
  /// In en, this message translates to:
  /// **'Asset Settings'**
  String get assetSettings;

  /// No description provided for @manualNoValuationYet.
  ///
  /// In en, this message translates to:
  /// **'Manual (No valuation yet)'**
  String get manualNoValuationYet;

  /// No description provided for @totalDeposited.
  ///
  /// In en, this message translates to:
  /// **'Total Deposited'**
  String get totalDeposited;

  /// No description provided for @investedCapital.
  ///
  /// In en, this message translates to:
  /// **'Invested Capital'**
  String get investedCapital;

  /// No description provided for @purchasePrice.
  ///
  /// In en, this message translates to:
  /// **'Purchase Price'**
  String get purchasePrice;

  /// No description provided for @currentMarketValue.
  ///
  /// In en, this message translates to:
  /// **'Current Market Value'**
  String get currentMarketValue;

  /// No description provided for @manualValuation.
  ///
  /// In en, this message translates to:
  /// **'Manual Valuation'**
  String get manualValuation;

  /// No description provided for @valueDifference.
  ///
  /// In en, this message translates to:
  /// **'Value Difference'**
  String get valueDifference;

  /// No description provided for @lastValuation.
  ///
  /// In en, this message translates to:
  /// **'Last valuation:'**
  String get lastValuation;

  /// No description provided for @operatingPerformance.
  ///
  /// In en, this message translates to:
  /// **'Operating Performance'**
  String get operatingPerformance;

  /// No description provided for @revenuesExpensesFromRunningTheAsset.
  ///
  /// In en, this message translates to:
  /// **'Revenues & expenses from running the asset, linked to financial accounts without changing market value.'**
  String get revenuesExpensesFromRunningTheAsset;

  /// No description provided for @revenues.
  ///
  /// In en, this message translates to:
  /// **'Revenues'**
  String get revenues;

  /// No description provided for @expenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expenses;

  /// No description provided for @netOperating.
  ///
  /// In en, this message translates to:
  /// **'Net Operating'**
  String get netOperating;

  /// No description provided for @capitalMovements.
  ///
  /// In en, this message translates to:
  /// **'Capital Movements'**
  String get capitalMovements;

  /// No description provided for @fundsTransferredBetweenFinancialWalletsAnd.
  ///
  /// In en, this message translates to:
  /// **'Funds transferred between financial wallets and the asset (invested capital or distributions), independent of operating income and expenses.'**
  String get fundsTransferredBetweenFinancialWalletsAnd;

  /// No description provided for @initialCapital.
  ///
  /// In en, this message translates to:
  /// **'Initial Capital'**
  String get initialCapital;

  /// No description provided for @additionsTopUp.
  ///
  /// In en, this message translates to:
  /// **'Additions / Top up'**
  String get additionsTopUp;

  /// No description provided for @withdrawals.
  ///
  /// In en, this message translates to:
  /// **'Withdrawals'**
  String get withdrawals;

  /// No description provided for @netInvestedCapital.
  ///
  /// In en, this message translates to:
  /// **'Net Invested Capital:'**
  String get netInvestedCapital;

  /// No description provided for @fundPerformance.
  ///
  /// In en, this message translates to:
  /// **'Fund Performance'**
  String get fundPerformance;

  /// No description provided for @estYield.
  ///
  /// In en, this message translates to:
  /// **'Est. Yield'**
  String get estYield;

  /// No description provided for @theAnnouncedRateIsAnEstimate.
  ///
  /// In en, this message translates to:
  /// **'The announced rate is an estimate only. Update real value via \"Update Value\" or fund statements.'**
  String get theAnnouncedRateIsAnEstimate;

  /// No description provided for @topUp.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp;

  /// No description provided for @update2.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update2;

  /// No description provided for @income2.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income2;

  /// No description provided for @expense2.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense2;

  /// No description provided for @addCapital.
  ///
  /// In en, this message translates to:
  /// **'Add Capital'**
  String get addCapital;

  /// No description provided for @transferMoneyFromAWalletInto.
  ///
  /// In en, this message translates to:
  /// **'Transfer money from a wallet into capital'**
  String get transferMoneyFromAWalletInto;

  /// No description provided for @withdrawCapitalToWallet.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Capital to Wallet'**
  String get withdrawCapitalToWallet;

  /// No description provided for @withdrawCapitalBackToAFinancial.
  ///
  /// In en, this message translates to:
  /// **'Withdraw capital back to a financial account'**
  String get withdrawCapitalBackToAFinancial;

  /// No description provided for @sellBusinessAsset.
  ///
  /// In en, this message translates to:
  /// **'Sell Business / Asset'**
  String get sellBusinessAsset;

  /// No description provided for @sellAsset.
  ///
  /// In en, this message translates to:
  /// **'Sell Asset'**
  String get sellAsset;

  /// No description provided for @recordSaleAmountAndTransferTo.
  ///
  /// In en, this message translates to:
  /// **'Record sale amount and transfer to financial account'**
  String get recordSaleAmountAndTransferTo;

  /// No description provided for @editAsset.
  ///
  /// In en, this message translates to:
  /// **'Edit Asset'**
  String get editAsset;

  /// No description provided for @deleteAsset.
  ///
  /// In en, this message translates to:
  /// **'Delete Asset'**
  String get deleteAsset;

  /// No description provided for @historyTransactions.
  ///
  /// In en, this message translates to:
  /// **'History & Transactions'**
  String get historyTransactions;

  /// No description provided for @records.
  ///
  /// In en, this message translates to:
  /// **'records'**
  String get records;

  /// No description provided for @noTransactionsRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No transactions recorded yet'**
  String get noTransactionsRecordedYet;

  /// No description provided for @valuation.
  ///
  /// In en, this message translates to:
  /// **'Valuation'**
  String get valuation;

  /// No description provided for @income3.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income3;

  /// No description provided for @expense3.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense3;

  /// No description provided for @topUp2.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp2;

  /// No description provided for @withdraw2.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw2;

  /// No description provided for @addCapital2.
  ///
  /// In en, this message translates to:
  /// **'Add Capital'**
  String get addCapital2;

  /// No description provided for @withdrawCapital.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Capital'**
  String get withdrawCapital;

  /// No description provided for @assetPurchase.
  ///
  /// In en, this message translates to:
  /// **'Asset Purchase'**
  String get assetPurchase;

  /// No description provided for @assetSale.
  ///
  /// In en, this message translates to:
  /// **'Asset Sale'**
  String get assetSale;

  /// No description provided for @delete2.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete2;

  /// No description provided for @updateAssetValuation.
  ///
  /// In en, this message translates to:
  /// **'Update Asset Valuation'**
  String get updateAssetValuation;

  /// No description provided for @recordYourEstimatedCurrentValuationOf.
  ///
  /// In en, this message translates to:
  /// **'Record your estimated current valuation of this asset.'**
  String get recordYourEstimatedCurrentValuationOf;

  /// No description provided for @saveValuation.
  ///
  /// In en, this message translates to:
  /// **'Save Valuation'**
  String get saveValuation;

  /// No description provided for @assetValuationUpdate.
  ///
  /// In en, this message translates to:
  /// **'Asset Valuation Update'**
  String get assetValuationUpdate;

  /// No description provided for @valuationUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Valuation updated successfully'**
  String get valuationUpdatedSuccessfully;

  /// No description provided for @rentalIncome.
  ///
  /// In en, this message translates to:
  /// **'Rental Income'**
  String get rentalIncome;

  /// No description provided for @operatingIncome.
  ///
  /// In en, this message translates to:
  /// **'Operating Income'**
  String get operatingIncome;

  /// No description provided for @revenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get revenue;

  /// No description provided for @recordOperatingIncome.
  ///
  /// In en, this message translates to:
  /// **'Record Operating Income'**
  String get recordOperatingIncome;

  /// No description provided for @operatingIncomeGoesIntoYourFinancial.
  ///
  /// In en, this message translates to:
  /// **'Operating income goes into your financial wallet without increasing asset value.'**
  String get operatingIncomeGoesIntoYourFinancial;

  /// No description provided for @receivingFinancialWallet.
  ///
  /// In en, this message translates to:
  /// **'Receiving Financial Wallet'**
  String get receivingFinancialWallet;

  /// No description provided for @recordIncome.
  ///
  /// In en, this message translates to:
  /// **'Record Income'**
  String get recordIncome;

  /// No description provided for @incomeRecordedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Income recorded successfully'**
  String get incomeRecordedSuccessfully;

  /// No description provided for @propertyMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Property Maintenance'**
  String get propertyMaintenance;

  /// No description provided for @carMaintenanceGas.
  ///
  /// In en, this message translates to:
  /// **'Car Maintenance & Gas'**
  String get carMaintenanceGas;

  /// No description provided for @operatingExpense.
  ///
  /// In en, this message translates to:
  /// **'Operating Expense'**
  String get operatingExpense;

  /// No description provided for @recordOperatingExpense.
  ///
  /// In en, this message translates to:
  /// **'Record Operating Expense'**
  String get recordOperatingExpense;

  /// No description provided for @expenseIsPaidFromAFinancial.
  ///
  /// In en, this message translates to:
  /// **'Expense is paid from a financial wallet and does not reduce asset valuation.'**
  String get expenseIsPaidFromAFinancial;

  /// No description provided for @payingFinancialWallet.
  ///
  /// In en, this message translates to:
  /// **'Paying Financial Wallet'**
  String get payingFinancialWallet;

  /// No description provided for @recordExpense.
  ///
  /// In en, this message translates to:
  /// **'Record Expense'**
  String get recordExpense;

  /// No description provided for @expenseRecordedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Expense recorded successfully'**
  String get expenseRecordedSuccessfully;

  /// No description provided for @topUpFund.
  ///
  /// In en, this message translates to:
  /// **'Top up Fund'**
  String get topUpFund;

  /// No description provided for @transferMoneyFromAWalletInto2.
  ///
  /// In en, this message translates to:
  /// **'Transfer money from a wallet into the fund, not a consumer expense.'**
  String get transferMoneyFromAWalletInto2;

  /// No description provided for @sourceFinancialWallet.
  ///
  /// In en, this message translates to:
  /// **'Source Financial Wallet'**
  String get sourceFinancialWallet;

  /// No description provided for @confirmTopUp.
  ///
  /// In en, this message translates to:
  /// **'Confirm Top up'**
  String get confirmTopUp;

  /// No description provided for @topUp3.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp3;

  /// No description provided for @topUpSuccessful.
  ///
  /// In en, this message translates to:
  /// **'Top up successful'**
  String get topUpSuccessful;

  /// No description provided for @withdrawFromFund.
  ///
  /// In en, this message translates to:
  /// **'Withdraw from Fund'**
  String get withdrawFromFund;

  /// No description provided for @transferMoneyFromTheFundBack.
  ///
  /// In en, this message translates to:
  /// **'Transfer money from the fund back to a wallet.'**
  String get transferMoneyFromTheFundBack;

  /// No description provided for @destinationFinancialWallet.
  ///
  /// In en, this message translates to:
  /// **'Destination Financial Wallet'**
  String get destinationFinancialWallet;

  /// No description provided for @confirmWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Confirm Withdrawal'**
  String get confirmWithdrawal;

  /// No description provided for @withdrawal.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal'**
  String get withdrawal;

  /// No description provided for @withdrawalSuccessful.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal successful'**
  String get withdrawalSuccessful;

  /// No description provided for @addBusinessCapital.
  ///
  /// In en, this message translates to:
  /// **'Add Business Capital'**
  String get addBusinessCapital;

  /// No description provided for @capitalInjectionFromAFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'Capital injection from a financial account into the business.'**
  String get capitalInjectionFromAFinancialAccount;

  /// No description provided for @sourceFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'Source Financial Account'**
  String get sourceFinancialAccount;

  /// No description provided for @confirmCapitalAdd.
  ///
  /// In en, this message translates to:
  /// **'Confirm Capital Add'**
  String get confirmCapitalAdd;

  /// No description provided for @capitalInjection.
  ///
  /// In en, this message translates to:
  /// **'Capital Injection'**
  String get capitalInjection;

  /// No description provided for @capitalAddedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Capital added successfully'**
  String get capitalAddedSuccessfully;

  /// No description provided for @withdrawCapitalToWallet2.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Capital to Wallet'**
  String get withdrawCapitalToWallet2;

  /// No description provided for @capitalDistributionFromBusinessBackInto.
  ///
  /// In en, this message translates to:
  /// **'Capital distribution from business back into your financial account.'**
  String get capitalDistributionFromBusinessBackInto;

  /// No description provided for @receivingFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'Receiving Financial Account'**
  String get receivingFinancialAccount;

  /// No description provided for @confirmCapitalWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Confirm Capital Withdrawal'**
  String get confirmCapitalWithdrawal;

  /// No description provided for @capitalDistribution.
  ///
  /// In en, this message translates to:
  /// **'Capital Distribution'**
  String get capitalDistribution;

  /// No description provided for @capitalWithdrawnSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Capital withdrawn successfully'**
  String get capitalWithdrawnSuccessfully;

  /// No description provided for @recordSaleAmountAndReceivingFinancial.
  ///
  /// In en, this message translates to:
  /// **'Record sale amount and receiving financial account while preserving history.'**
  String get recordSaleAmountAndReceivingFinancial;

  /// No description provided for @receivingFinancialWallet2.
  ///
  /// In en, this message translates to:
  /// **'Receiving Financial Wallet'**
  String get receivingFinancialWallet2;

  /// No description provided for @confirmSale.
  ///
  /// In en, this message translates to:
  /// **'Confirm Sale'**
  String get confirmSale;

  /// No description provided for @assetSoldSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Asset sold successfully'**
  String get assetSoldSuccessfully;

  /// No description provided for @transferValueToDefaultWalletThen.
  ///
  /// In en, this message translates to:
  /// **'Transfer value to default wallet then delete'**
  String get transferValueToDefaultWalletThen;

  /// No description provided for @writeOffDeleteOnly.
  ///
  /// In en, this message translates to:
  /// **'Write off, delete only'**
  String get writeOffDeleteOnly;

  /// No description provided for @assetDeletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Asset deleted successfully'**
  String get assetDeletedSuccessfully;

  /// No description provided for @areYouSureYouWantTo2.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this transaction? Any financial effect will be reversed.'**
  String get areYouSureYouWantTo2;

  /// No description provided for @transactionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted'**
  String get transactionDeleted;

  /// No description provided for @assetName.
  ///
  /// In en, this message translates to:
  /// **'Asset Name'**
  String get assetName;

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (Optional)'**
  String get noteOptional;

  /// No description provided for @hideFromNetWorth.
  ///
  /// In en, this message translates to:
  /// **'Hide from Net Worth'**
  String get hideFromNetWorth;

  /// No description provided for @excludesFromWealthTotalsWhileKeeping.
  ///
  /// In en, this message translates to:
  /// **'Excludes from Wealth totals while keeping card visible'**
  String get excludesFromWealthTotalsWhileKeeping;

  /// No description provided for @settingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Settings saved'**
  String get settingsSaved;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @title2.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title2;

  /// No description provided for @noFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'No Financial Account'**
  String get noFinancialAccount;

  /// No description provided for @noteOptional2.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)...'**
  String get noteOptional2;

  /// No description provided for @editGold.
  ///
  /// In en, this message translates to:
  /// **'Edit Gold'**
  String get editGold;

  /// No description provided for @editSilver.
  ///
  /// In en, this message translates to:
  /// **'Edit Silver'**
  String get editSilver;

  /// No description provided for @deleteGold.
  ///
  /// In en, this message translates to:
  /// **'Delete gold'**
  String get deleteGold;

  /// No description provided for @deleteSilver.
  ///
  /// In en, this message translates to:
  /// **'Delete silver'**
  String get deleteSilver;

  /// No description provided for @deleteGoldQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete Gold?'**
  String get deleteGoldQuestion;

  /// No description provided for @deleteSilverQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete Silver?'**
  String get deleteSilverQuestion;

  /// No description provided for @metalWeightKaratSummary.
  ///
  /// In en, this message translates to:
  /// **'{weight} g · {karat}'**
  String metalWeightKaratSummary(String weight, String karat);

  /// No description provided for @metalPaidTotal.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount} {currency}'**
  String metalPaidTotal(String amount, String currency);

  /// No description provided for @metalKaratGold.
  ///
  /// In en, this message translates to:
  /// **'{karat}K gold'**
  String metalKaratGold(String karat);

  /// No description provided for @metalKaratSilver.
  ///
  /// In en, this message translates to:
  /// **'{karat}K silver'**
  String metalKaratSilver(String karat);

  /// No description provided for @metalKaratWeightSummary.
  ///
  /// In en, this message translates to:
  /// **'{karat}K · {weight} g'**
  String metalKaratWeightSummary(String karat, String weight);

  /// No description provided for @metalBoughtWeightKarat.
  ///
  /// In en, this message translates to:
  /// **'Bought {weight} g · {karat}K'**
  String metalBoughtWeightKarat(String weight, String karat);

  /// No description provided for @metalGiftedWeightKarat.
  ///
  /// In en, this message translates to:
  /// **'Gifted {weight} g · {karat}K'**
  String metalGiftedWeightKarat(String weight, String karat);

  /// No description provided for @metalSoldWeightKarat.
  ///
  /// In en, this message translates to:
  /// **'Sold {weight} g · {karat}K'**
  String metalSoldWeightKarat(String weight, String karat);

  /// No description provided for @metalMarketPriceQuote.
  ///
  /// In en, this message translates to:
  /// **'Market: {price} {currency}'**
  String metalMarketPriceQuote(String price, String currency);

  /// No description provided for @metalMaxWeight.
  ///
  /// In en, this message translates to:
  /// **'Max {weight}'**
  String metalMaxWeight(String weight);

  /// No description provided for @metalValidWeightRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid weight between 0 and {maxWeight}g'**
  String metalValidWeightRange(String maxWeight);

  /// No description provided for @assetWithdrawalExceedsBalance.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal amount ({amount}) exceeds available asset balance ({available} {currency})'**
  String assetWithdrawalExceedsBalance(
    String amount,
    String available,
    String currency,
  );

  /// No description provided for @assetCurrentValuePrompt.
  ///
  /// In en, this message translates to:
  /// **'Current asset value is {balance} {currency}. What would you like to do?'**
  String assetCurrentValuePrompt(String balance, String currency);

  /// No description provided for @assetCurrencyMismatchNote.
  ///
  /// In en, this message translates to:
  /// **'Note: Wallet currency differs from asset ({currency}). Amount will be converted at live exchange rate.'**
  String assetCurrencyMismatchNote(String currency);

  /// No description provided for @enUs.
  ///
  /// In en, this message translates to:
  /// **'en_US'**
  String get enUs;

  /// No description provided for @adjustBalance.
  ///
  /// In en, this message translates to:
  /// **'Adjust Balance'**
  String get adjustBalance;

  /// No description provided for @currentBalance.
  ///
  /// In en, this message translates to:
  /// **'Current Balance'**
  String get currentBalance;

  /// No description provided for @newBalance.
  ///
  /// In en, this message translates to:
  /// **'New Balance'**
  String get newBalance;

  /// No description provided for @updateBalance.
  ///
  /// In en, this message translates to:
  /// **'Update Balance'**
  String get updateBalance;

  /// No description provided for @bankAccount2.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get bankAccount2;

  /// No description provided for @creditAccount.
  ///
  /// In en, this message translates to:
  /// **'Credit account'**
  String get creditAccount;

  /// No description provided for @eWallet.
  ///
  /// In en, this message translates to:
  /// **'E-wallet'**
  String get eWallet;

  /// No description provided for @cash2.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash2;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @selectEWallet.
  ///
  /// In en, this message translates to:
  /// **'Select E-Wallet'**
  String get selectEWallet;

  /// No description provided for @selectYourMobileWalletToConfigure.
  ///
  /// In en, this message translates to:
  /// **'Select your mobile wallet to configure it'**
  String get selectYourMobileWalletToConfigure;

  /// No description provided for @accountIcon.
  ///
  /// In en, this message translates to:
  /// **'Account icon'**
  String get accountIcon;

  /// No description provided for @smsPhrases.
  ///
  /// In en, this message translates to:
  /// **'SMS phrases'**
  String get smsPhrases;

  /// No description provided for @phraseToIdentifySms.
  ///
  /// In en, this message translates to:
  /// **'Phrase to identify SMS'**
  String get phraseToIdentifySms;

  /// No description provided for @theDefaultAccountCannotBeDeleted.
  ///
  /// In en, this message translates to:
  /// **'The default account cannot be deleted'**
  String get theDefaultAccountCannotBeDeleted;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get deleteAccount;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Account deleted'**
  String get accountDeleted;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Account Name'**
  String get accountName;

  /// No description provided for @iconColor.
  ///
  /// In en, this message translates to:
  /// **'Icon & Color'**
  String get iconColor;

  /// No description provided for @bankOrApp.
  ///
  /// In en, this message translates to:
  /// **'Bank or app'**
  String get bankOrApp;

  /// No description provided for @provider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get provider;

  /// No description provided for @cardNumbers.
  ///
  /// In en, this message translates to:
  /// **'Card numbers'**
  String get cardNumbers;

  /// No description provided for @countedInTotals.
  ///
  /// In en, this message translates to:
  /// **'Counted in totals'**
  String get countedInTotals;

  /// No description provided for @addInstapayFeeAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Add InstaPay fee automatically'**
  String get addInstapayFeeAutomatically;

  /// No description provided for @turnOffIfYourBankS.
  ///
  /// In en, this message translates to:
  /// **'Turn off if your bank\'s SMS already includes the fee.'**
  String get turnOffIfYourBankS;

  /// No description provided for @atmWithdrawalsLandHere.
  ///
  /// In en, this message translates to:
  /// **'ATM withdrawals land here'**
  String get atmWithdrawalsLandHere;

  /// No description provided for @cashYouWithdrawIsAddedTo.
  ///
  /// In en, this message translates to:
  /// **'Cash you withdraw is added to this account. To move it, turn this on from the other one.'**
  String get cashYouWithdrawIsAddedTo;

  /// No description provided for @defaultAccount.
  ///
  /// In en, this message translates to:
  /// **'Default account'**
  String get defaultAccount;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @smsNumbers.
  ///
  /// In en, this message translates to:
  /// **'SMS Numbers'**
  String get smsNumbers;

  /// No description provided for @forSmsTracking.
  ///
  /// In en, this message translates to:
  /// **'For SMS tracking'**
  String get forSmsTracking;

  /// No description provided for @addAnyNumberYourBankShows.
  ///
  /// In en, this message translates to:
  /// **'Add any number your bank shows in its texts, exactly as it appears. When a message with that number arrives, the expense lands here automatically.'**
  String get addAnyNumberYourBankShows;

  /// No description provided for @anyNumberFromYourBankS.
  ///
  /// In en, this message translates to:
  /// **'Any number from your bank\'s text'**
  String get anyNumberFromYourBankS;

  /// No description provided for @typeItExactlyAsYourBank.
  ///
  /// In en, this message translates to:
  /// **'Type it exactly as your bank writes it, any length. Add every number you see, from every account and card.'**
  String get typeItExactlyAsYourBank;

  /// No description provided for @cannotTransferToSameAccount.
  ///
  /// In en, this message translates to:
  /// **'Cannot transfer to same account'**
  String get cannotTransferToSameAccount;

  /// No description provided for @transferCompleted.
  ///
  /// In en, this message translates to:
  /// **'Transfer completed 🚀'**
  String get transferCompleted;

  /// No description provided for @cash3.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash3;

  /// No description provided for @selectCategory2.
  ///
  /// In en, this message translates to:
  /// **'Select Category'**
  String get selectCategory2;

  /// No description provided for @editTransaction.
  ///
  /// In en, this message translates to:
  /// **'Edit Transaction'**
  String get editTransaction;

  /// No description provided for @expense4.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense4;

  /// No description provided for @fromAccount.
  ///
  /// In en, this message translates to:
  /// **'From account'**
  String get fromAccount;

  /// No description provided for @toAccount.
  ///
  /// In en, this message translates to:
  /// **'To account'**
  String get toAccount;

  /// No description provided for @category2.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category2;

  /// No description provided for @noteDescription.
  ///
  /// In en, this message translates to:
  /// **'Note / Description'**
  String get noteDescription;

  /// No description provided for @pickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick date'**
  String get pickDate;

  /// No description provided for @selectCategory3.
  ///
  /// In en, this message translates to:
  /// **'Select Category'**
  String get selectCategory3;

  /// No description provided for @searchCategories2.
  ///
  /// In en, this message translates to:
  /// **'Search categories...'**
  String get searchCategories2;

  /// No description provided for @noMatchingCategoriesFound.
  ///
  /// In en, this message translates to:
  /// **'No matching categories found'**
  String get noMatchingCategoriesFound;

  /// No description provided for @noCategoriesAvailable2.
  ///
  /// In en, this message translates to:
  /// **'No categories available'**
  String get noCategoriesAvailable2;

  /// No description provided for @mostUsed.
  ///
  /// In en, this message translates to:
  /// **'Most Used'**
  String get mostUsed;

  /// No description provided for @others.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get others;

  /// No description provided for @addCategory2.
  ///
  /// In en, this message translates to:
  /// **'Add Category'**
  String get addCategory2;

  /// No description provided for @fromAccount2.
  ///
  /// In en, this message translates to:
  /// **'From Account'**
  String get fromAccount2;

  /// No description provided for @toAccount2.
  ///
  /// In en, this message translates to:
  /// **'To Account'**
  String get toAccount2;

  /// No description provided for @selectAccount.
  ///
  /// In en, this message translates to:
  /// **'Select Account'**
  String get selectAccount;

  /// No description provided for @noAccountsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No accounts available'**
  String get noAccountsAvailable;

  /// No description provided for @removeWidget.
  ///
  /// In en, this message translates to:
  /// **'Remove widget?'**
  String get removeWidget;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @currentCarValue.
  ///
  /// In en, this message translates to:
  /// **'Current Car Value'**
  String get currentCarValue;

  /// No description provided for @currentPropertyValue.
  ///
  /// In en, this message translates to:
  /// **'Current Property Value'**
  String get currentPropertyValue;

  /// No description provided for @currentBusinessValue.
  ///
  /// In en, this message translates to:
  /// **'Current Business Value'**
  String get currentBusinessValue;

  /// No description provided for @currentFundValue.
  ///
  /// In en, this message translates to:
  /// **'Current Fund Value'**
  String get currentFundValue;

  /// No description provided for @currentAssetValue.
  ///
  /// In en, this message translates to:
  /// **'Current Asset Value'**
  String get currentAssetValue;

  /// No description provided for @monthlySpent.
  ///
  /// In en, this message translates to:
  /// **'Monthly spent'**
  String get monthlySpent;

  /// No description provided for @lastValuation2.
  ///
  /// In en, this message translates to:
  /// **'Last valuation:'**
  String get lastValuation2;

  /// No description provided for @purchasePrice2.
  ///
  /// In en, this message translates to:
  /// **'Purchase price:'**
  String get purchasePrice2;

  /// No description provided for @manualValuationTapForDetails.
  ///
  /// In en, this message translates to:
  /// **'Manual valuation · Tap for details'**
  String get manualValuationTapForDetails;

  /// No description provided for @topUp4.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp4;

  /// No description provided for @withdraw3.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw3;

  /// No description provided for @viewDetails.
  ///
  /// In en, this message translates to:
  /// **'View Details'**
  String get viewDetails;

  /// No description provided for @topUp5.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp5;

  /// No description provided for @withdraw4.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw4;

  /// No description provided for @updateValuation.
  ///
  /// In en, this message translates to:
  /// **'Update Valuation'**
  String get updateValuation;

  /// No description provided for @recordIncome2.
  ///
  /// In en, this message translates to:
  /// **'Record Income'**
  String get recordIncome2;

  /// No description provided for @recordExpense2.
  ///
  /// In en, this message translates to:
  /// **'Record Expense'**
  String get recordExpense2;

  /// No description provided for @editAccount.
  ///
  /// In en, this message translates to:
  /// **'Edit Account'**
  String get editAccount;

  /// No description provided for @viewAssetDetails.
  ///
  /// In en, this message translates to:
  /// **'View Asset Details'**
  String get viewAssetDetails;

  /// No description provided for @topUpFund2.
  ///
  /// In en, this message translates to:
  /// **'Top up Fund'**
  String get topUpFund2;

  /// No description provided for @withdrawFromFund2.
  ///
  /// In en, this message translates to:
  /// **'Withdraw from Fund'**
  String get withdrawFromFund2;

  /// No description provided for @withdrawCapital2.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Capital'**
  String get withdrawCapital2;

  /// No description provided for @spendingThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Spending this month'**
  String get spendingThisMonth;

  /// No description provided for @budgetLeft.
  ///
  /// In en, this message translates to:
  /// **'Budget left'**
  String get budgetLeft;

  /// No description provided for @moneyFlow.
  ///
  /// In en, this message translates to:
  /// **'Money flow'**
  String get moneyFlow;

  /// No description provided for @incomeBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Income breakdown'**
  String get incomeBreakdown;

  /// No description provided for @accounts2.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts2;

  /// No description provided for @customizeInsights.
  ///
  /// In en, this message translates to:
  /// **'Customize insights'**
  String get customizeInsights;

  /// No description provided for @chooseWhatAppearsOnYourHome.
  ///
  /// In en, this message translates to:
  /// **'Choose what appears on your home screen'**
  String get chooseWhatAppearsOnYourHome;

  /// No description provided for @noCategoryYet.
  ///
  /// In en, this message translates to:
  /// **'No category yet'**
  String get noCategoryYet;

  /// No description provided for @noRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'No recent activity'**
  String get noRecentActivity;

  /// No description provided for @setABudget.
  ///
  /// In en, this message translates to:
  /// **'Set a budget'**
  String get setABudget;

  /// No description provided for @tapToGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Tap to get started'**
  String get tapToGetStarted;

  /// No description provided for @incomeMinusExpenses.
  ///
  /// In en, this message translates to:
  /// **'Income minus expenses'**
  String get incomeMinusExpenses;

  /// No description provided for @savingsRate2.
  ///
  /// In en, this message translates to:
  /// **'Savings rate'**
  String get savingsRate2;

  /// No description provided for @insights2.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get insights2;

  /// No description provided for @analytics2.
  ///
  /// In en, this message translates to:
  /// **'Analytics ›'**
  String get analytics2;

  /// No description provided for @subscriptions2.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions ›'**
  String get subscriptions2;

  /// No description provided for @spending.
  ///
  /// In en, this message translates to:
  /// **'SPENDING'**
  String get spending;

  /// No description provided for @moneyInOut.
  ///
  /// In en, this message translates to:
  /// **'MONEY IN & OUT'**
  String get moneyInOut;

  /// No description provided for @plans.
  ///
  /// In en, this message translates to:
  /// **'PLANS'**
  String get plans;

  /// No description provided for @wealth.
  ///
  /// In en, this message translates to:
  /// **'WEALTH'**
  String get wealth;

  /// No description provided for @addWidget.
  ///
  /// In en, this message translates to:
  /// **'Add widget'**
  String get addWidget;

  /// No description provided for @chooseWhatAppearsOnYourHome2.
  ///
  /// In en, this message translates to:
  /// **'Choose what appears on your home screen.'**
  String get chooseWhatAppearsOnYourHome2;

  /// No description provided for @allWidgetsAreOnYourHome.
  ///
  /// In en, this message translates to:
  /// **'All widgets are on your home screen'**
  String get allWidgetsAreOnYourHome;

  /// No description provided for @spending2.
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get spending2;

  /// No description provided for @moneyInOut2.
  ///
  /// In en, this message translates to:
  /// **'Money in & out'**
  String get moneyInOut2;

  /// No description provided for @plans2.
  ///
  /// In en, this message translates to:
  /// **'Plans'**
  String get plans2;

  /// No description provided for @topSpendingDailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Top Spending, Daily Average'**
  String get topSpendingDailyAverage;

  /// No description provided for @moneyFlowSavingsRate.
  ///
  /// In en, this message translates to:
  /// **'Money Flow, Savings Rate'**
  String get moneyFlowSavingsRate;

  /// No description provided for @subscriptionsBudget.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions, Budget'**
  String get subscriptionsBudget;

  /// No description provided for @accountsInvestments.
  ///
  /// In en, this message translates to:
  /// **'Accounts, Investments'**
  String get accountsInvestments;

  /// No description provided for @arrangeSections.
  ///
  /// In en, this message translates to:
  /// **'Arrange sections'**
  String get arrangeSections;

  /// No description provided for @dragToChangeTheirOrderOn.
  ///
  /// In en, this message translates to:
  /// **'Drag to change their order on your home screen.'**
  String get dragToChangeTheirOrderOn;

  /// No description provided for @noCategoryData.
  ///
  /// In en, this message translates to:
  /// **'No category data'**
  String get noCategoryData;

  /// No description provided for @general.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @topSpending.
  ///
  /// In en, this message translates to:
  /// **'Top Spending'**
  String get topSpending;

  /// No description provided for @nothingDue.
  ///
  /// In en, this message translates to:
  /// **'Nothing due'**
  String get nothingDue;

  /// No description provided for @dueToday2.
  ///
  /// In en, this message translates to:
  /// **'Due today!'**
  String get dueToday2;

  /// No description provided for @dueTomorrow2.
  ///
  /// In en, this message translates to:
  /// **'Due tomorrow'**
  String get dueTomorrow2;

  /// No description provided for @noSubscriptionsYet.
  ///
  /// In en, this message translates to:
  /// **'No subscriptions yet'**
  String get noSubscriptionsYet;

  /// No description provided for @setBudget2.
  ///
  /// In en, this message translates to:
  /// **'Set Budget'**
  String get setBudget2;

  /// No description provided for @overLimit2.
  ///
  /// In en, this message translates to:
  /// **'Over limit'**
  String get overLimit2;

  /// No description provided for @tapToSetMonthlyBudget2.
  ///
  /// In en, this message translates to:
  /// **'Tap to set monthly budget'**
  String get tapToSetMonthlyBudget2;

  /// No description provided for @moneyFlow2.
  ///
  /// In en, this message translates to:
  /// **'Money Flow'**
  String get moneyFlow2;

  /// No description provided for @leftOver.
  ///
  /// In en, this message translates to:
  /// **'Left over'**
  String get leftOver;

  /// No description provided for @deficit2.
  ///
  /// In en, this message translates to:
  /// **'Deficit'**
  String get deficit2;

  /// No description provided for @accountBalance.
  ///
  /// In en, this message translates to:
  /// **'Account balance'**
  String get accountBalance;

  /// No description provided for @v1Account.
  ///
  /// In en, this message translates to:
  /// **'1 account'**
  String get v1Account;

  /// No description provided for @dailyAverage2.
  ///
  /// In en, this message translates to:
  /// **'Daily Average'**
  String get dailyAverage2;

  /// No description provided for @dailyAverage3.
  ///
  /// In en, this message translates to:
  /// **'Daily Average'**
  String get dailyAverage3;

  /// No description provided for @investments.
  ///
  /// In en, this message translates to:
  /// **'Investments'**
  String get investments;

  /// No description provided for @addOne.
  ///
  /// In en, this message translates to:
  /// **'Add one'**
  String get addOne;

  /// No description provided for @trackYourInvestmentsHere.
  ///
  /// In en, this message translates to:
  /// **'Track your investments here'**
  String get trackYourInvestmentsHere;

  /// No description provided for @analytics3.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get analytics3;

  /// No description provided for @addYourRecurringIncome.
  ///
  /// In en, this message translates to:
  /// **'Add your recurring income'**
  String get addYourRecurringIncome;

  /// No description provided for @balanceUpdatedForAccount.
  ///
  /// In en, this message translates to:
  /// **'Balance updated successfully for \"{name}\"'**
  String balanceUpdatedForAccount(String name);

  /// No description provided for @accountWillBeDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} will be deleted.'**
  String accountWillBeDeleted(String name);

  /// No description provided for @addNumberFromBankTexts.
  ///
  /// In en, this message translates to:
  /// **'Add a number from your bank\'s texts'**
  String get addNumberFromBankTexts;

  /// No description provided for @addAnotherNumber.
  ///
  /// In en, this message translates to:
  /// **'Add another number'**
  String get addAnotherNumber;

  /// No description provided for @itemWillBeRemovedFromHome.
  ///
  /// In en, this message translates to:
  /// **'\"{label}\" will be removed from Home.'**
  String itemWillBeRemovedFromHome(String label);

  /// No description provided for @percentUsed.
  ///
  /// In en, this message translates to:
  /// **'{percent}% used'**
  String percentUsed(int percent);

  /// No description provided for @accountsCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} accounts'**
  String accountsCountLabel(int count);

  /// No description provided for @keptOfTotalIncome.
  ///
  /// In en, this message translates to:
  /// **'kept of the {amount}'**
  String keptOfTotalIncome(String amount);

  /// No description provided for @acrossAccountsCount.
  ///
  /// In en, this message translates to:
  /// **'across {count} accounts'**
  String acrossAccountsCount(int count);

  /// No description provided for @averageOverDays.
  ///
  /// In en, this message translates to:
  /// **'Average over {days} days'**
  String averageOverDays(int days);

  /// No description provided for @investmentsCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} investments'**
  String investmentsCountLabel(int count);

  /// No description provided for @stocksCrypto.
  ///
  /// In en, this message translates to:
  /// **'Stocks & Crypto'**
  String get stocksCrypto;

  /// No description provided for @investmentPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Investment Portfolio'**
  String get investmentPortfolio;

  /// No description provided for @moneyMarketFund2.
  ///
  /// In en, this message translates to:
  /// **'Money Market Fund'**
  String get moneyMarketFund2;

  /// No description provided for @apartment.
  ///
  /// In en, this message translates to:
  /// **'Apartment'**
  String get apartment;

  /// No description provided for @business2.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get business2;

  /// No description provided for @personalAsset2.
  ///
  /// In en, this message translates to:
  /// **'Personal Asset'**
  String get personalAsset2;

  /// No description provided for @whatAreYouAdding.
  ///
  /// In en, this message translates to:
  /// **'What are you adding?'**
  String get whatAreYouAdding;

  /// No description provided for @assetCategory.
  ///
  /// In en, this message translates to:
  /// **'Asset Category'**
  String get assetCategory;

  /// No description provided for @annualYield.
  ///
  /// In en, this message translates to:
  /// **'Annual Yield'**
  String get annualYield;

  /// No description provided for @assetValueChange.
  ///
  /// In en, this message translates to:
  /// **'Asset Value Change'**
  String get assetValueChange;

  /// No description provided for @investmentMarket.
  ///
  /// In en, this message translates to:
  /// **'Investment Market'**
  String get investmentMarket;

  /// No description provided for @trackingMethod.
  ///
  /// In en, this message translates to:
  /// **'Tracking Method'**
  String get trackingMethod;

  /// No description provided for @cardSmsNumbers.
  ///
  /// In en, this message translates to:
  /// **'Card SMS Numbers'**
  String get cardSmsNumbers;

  /// No description provided for @chooseAnAccountTypeToCustomize.
  ///
  /// In en, this message translates to:
  /// **'Choose an account type to customize tracking'**
  String get chooseAnAccountTypeToCustomize;

  /// No description provided for @chooseInvestmentOrAssetTypeTo.
  ///
  /// In en, this message translates to:
  /// **'Choose investment or asset type to track value and yields'**
  String get chooseInvestmentOrAssetTypeTo;

  /// No description provided for @estimatedAnnualYieldGuidelineOnly.
  ///
  /// In en, this message translates to:
  /// **'Estimated annual yield (guideline only)'**
  String get estimatedAnnualYieldGuidelineOnly;

  /// No description provided for @automaticEstimateOrManualUpdate.
  ///
  /// In en, this message translates to:
  /// **'Automatic estimate or manual update'**
  String get automaticEstimateOrManualUpdate;

  /// No description provided for @chooseMarketOrPlatformManagingYour.
  ///
  /// In en, this message translates to:
  /// **'Choose market or platform managing your portfolio'**
  String get chooseMarketOrPlatformManagingYour;

  /// No description provided for @howDoesYourBankNotifyYou.
  ///
  /// In en, this message translates to:
  /// **'How does your bank notify you of purchases?'**
  String get howDoesYourBankNotifyYou;

  /// No description provided for @theNumberThatAppearsInBank.
  ///
  /// In en, this message translates to:
  /// **'The number that appears in bank SMS'**
  String get theNumberThatAppearsInBank;

  /// No description provided for @enterAccountDetailsToSaveImmediately.
  ///
  /// In en, this message translates to:
  /// **'Enter account details to save immediately'**
  String get enterAccountDetailsToSaveImmediately;

  /// No description provided for @pleaseEnterAccountOrWalletName.
  ///
  /// In en, this message translates to:
  /// **'Please enter account or wallet name'**
  String get pleaseEnterAccountOrWalletName;

  /// No description provided for @moneyYouCanSpend.
  ///
  /// In en, this message translates to:
  /// **'MONEY YOU CAN SPEND'**
  String get moneyYouCanSpend;

  /// No description provided for @thingsYouOwn.
  ///
  /// In en, this message translates to:
  /// **'THINGS YOU OWN'**
  String get thingsYouOwn;

  /// No description provided for @moneyMarketFund3.
  ///
  /// In en, this message translates to:
  /// **'Money market fund'**
  String get moneyMarketFund3;

  /// No description provided for @moneyMarketFundWithEstimatedAnnual.
  ///
  /// In en, this message translates to:
  /// **'Money market fund with estimated annual yield, top-ups, and withdrawals'**
  String get moneyMarketFundWithEstimatedAnnual;

  /// No description provided for @apartmentOrLand.
  ///
  /// In en, this message translates to:
  /// **'Apartment or land'**
  String get apartmentOrLand;

  /// No description provided for @residentialCommercialApartmentOrLand.
  ///
  /// In en, this message translates to:
  /// **'Residential, commercial apartment, or land'**
  String get residentialCommercialApartmentOrLand;

  /// No description provided for @personalVehicleAutomobileOrRide.
  ///
  /// In en, this message translates to:
  /// **'Personal vehicle, automobile, or ride'**
  String get personalVehicleAutomobileOrRide;

  /// No description provided for @business3.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get business3;

  /// No description provided for @aStartupCompanyRetailShopOr.
  ///
  /// In en, this message translates to:
  /// **'A startup, company, retail shop, or venture'**
  String get aStartupCompanyRetailShopOr;

  /// No description provided for @stocksAndCrypto.
  ///
  /// In en, this message translates to:
  /// **'Stocks and crypto'**
  String get stocksAndCrypto;

  /// No description provided for @stockMarketPortfoliosAndDigitalAssets.
  ///
  /// In en, this message translates to:
  /// **'Stock market portfolios and digital assets'**
  String get stockMarketPortfoliosAndDigitalAssets;

  /// No description provided for @somethingElseYouOwn.
  ///
  /// In en, this message translates to:
  /// **'Something else you own'**
  String get somethingElseYouOwn;

  /// No description provided for @valuablesCollectiblesArtOrOtherAssets.
  ///
  /// In en, this message translates to:
  /// **'Valuables, collectibles, art, or other assets'**
  String get valuablesCollectiblesArtOrOtherAssets;

  /// No description provided for @egyptianStocksEgx.
  ///
  /// In en, this message translates to:
  /// **'Egyptian Stocks (EGX)'**
  String get egyptianStocksEgx;

  /// No description provided for @thndrEfgHermesMubasherOstoul.
  ///
  /// In en, this message translates to:
  /// **'Thndr, EFG Hermes, Mubasher, Ostoul'**
  String get thndrEfgHermesMubasherOstoul;

  /// No description provided for @usGlobalStocks.
  ///
  /// In en, this message translates to:
  /// **'US & Global Stocks'**
  String get usGlobalStocks;

  /// No description provided for @interactiveBrokersBarakaTrading212.
  ///
  /// In en, this message translates to:
  /// **'Interactive Brokers, Baraka, Trading212'**
  String get interactiveBrokersBarakaTrading212;

  /// No description provided for @cryptocurrency.
  ///
  /// In en, this message translates to:
  /// **'Cryptocurrency'**
  String get cryptocurrency;

  /// No description provided for @binanceBybitColdWalletMetamask.
  ///
  /// In en, this message translates to:
  /// **'Binance, Bybit, Cold Wallet, Metamask'**
  String get binanceBybitColdWalletMetamask;

  /// No description provided for @otherPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Other Portfolio'**
  String get otherPortfolio;

  /// No description provided for @managedFundsDiverseInvestmentPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Managed funds, diverse investment portfolio'**
  String get managedFundsDiverseInvestmentPortfolio;

  /// No description provided for @whatDoesItPayAYear.
  ///
  /// In en, this message translates to:
  /// **'What does it pay a year?'**
  String get whatDoesItPayAYear;

  /// No description provided for @theYearlyRateAnnouncedByThe.
  ///
  /// In en, this message translates to:
  /// **'The yearly rate announced by the fund (an estimate only; no automatic daily yield is added. Valuation is updated manually based on statements).'**
  String get theYearlyRateAnnouncedByThe;

  /// No description provided for @aYear.
  ///
  /// In en, this message translates to:
  /// **'% a year'**
  String get aYear;

  /// No description provided for @doesItsValueChangeOnIts.
  ///
  /// In en, this message translates to:
  /// **'Does its value change on its own?'**
  String get doesItsValueChangeOnIts;

  /// No description provided for @thePrimaryAndReliableModeFor.
  ///
  /// In en, this message translates to:
  /// **'The primary and reliable mode for asset valuation is manual updating. Automatic annual estimates are purely illustrative and not actual market prices.'**
  String get thePrimaryAndReliableModeFor;

  /// No description provided for @noILlUpdateItMyself.
  ///
  /// In en, this message translates to:
  /// **'No, I\'ll update it myself'**
  String get noILlUpdateItMyself;

  /// No description provided for @mahfaztiRemindsYouToUpdateIt.
  ///
  /// In en, this message translates to:
  /// **'Mahfazti reminds you to update it'**
  String get mahfaztiRemindsYouToUpdateIt;

  /// No description provided for @yesAbout.
  ///
  /// In en, this message translates to:
  /// **'Yes, about'**
  String get yesAbout;

  /// No description provided for @v3Months.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get v3Months;

  /// No description provided for @v6Months.
  ///
  /// In en, this message translates to:
  /// **'6 months'**
  String get v6Months;

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get never;

  /// No description provided for @up.
  ///
  /// In en, this message translates to:
  /// **'Up'**
  String get up;

  /// No description provided for @down.
  ///
  /// In en, this message translates to:
  /// **'Down'**
  String get down;

  /// No description provided for @every3Months.
  ///
  /// In en, this message translates to:
  /// **'Every 3 months'**
  String get every3Months;

  /// No description provided for @every6Months.
  ///
  /// In en, this message translates to:
  /// **'Every 6 months'**
  String get every6Months;

  /// No description provided for @egxStocks.
  ///
  /// In en, this message translates to:
  /// **'EGX Stocks'**
  String get egxStocks;

  /// No description provided for @usStocks.
  ///
  /// In en, this message translates to:
  /// **'US Stocks'**
  String get usStocks;

  /// No description provided for @crypto.
  ///
  /// In en, this message translates to:
  /// **'Crypto'**
  String get crypto;

  /// No description provided for @portfolio.
  ///
  /// In en, this message translates to:
  /// **'Portfolio'**
  String get portfolio;

  /// No description provided for @chooseHowYourBankAlertsYou.
  ///
  /// In en, this message translates to:
  /// **'Choose how your bank alerts you so we can track transactions accurately'**
  String get chooseHowYourBankAlertsYou;

  /// No description provided for @smsMessages.
  ///
  /// In en, this message translates to:
  /// **'SMS Messages'**
  String get smsMessages;

  /// No description provided for @popular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get popular;

  /// No description provided for @textMessagesReceivedFromYourBank.
  ///
  /// In en, this message translates to:
  /// **'Text messages received from your bank upon card purchases'**
  String get textMessagesReceivedFromYourBank;

  /// No description provided for @appPushNotification.
  ///
  /// In en, this message translates to:
  /// **'App Push Notification'**
  String get appPushNotification;

  /// No description provided for @pushNotificationsFromYourMobileBanking.
  ///
  /// In en, this message translates to:
  /// **'Push notifications from your mobile banking or wallet app'**
  String get pushNotificationsFromYourMobileBanking;

  /// No description provided for @numberFromBankSms.
  ///
  /// In en, this message translates to:
  /// **'Number from bank SMS'**
  String get numberFromBankSms;

  /// No description provided for @enterTheLast4DigitsOf.
  ///
  /// In en, this message translates to:
  /// **'Enter the last 4 digits of your card or identifier shown in bank SMS. You can add multiple cards.'**
  String get enterTheLast4DigitsOf;

  /// No description provided for @last4DigitsEG8920.
  ///
  /// In en, this message translates to:
  /// **'Last 4 digits (e.g. 8920)'**
  String get last4DigitsEG8920;

  /// No description provided for @notSureSeeBankSmsExamples.
  ///
  /// In en, this message translates to:
  /// **'Not sure? See bank SMS examples'**
  String get notSureSeeBankSmsExamples;

  /// No description provided for @cibSmsExample.
  ///
  /// In en, this message translates to:
  /// **'Purchase of EGP 350.00 with your card ending **8920 at Spinneys. Available balance...'**
  String get cibSmsExample;

  /// No description provided for @nbeSmsExample.
  ///
  /// In en, this message translates to:
  /// **'EGP 120.00 debited from purchase card ****4311 on 23/10/2026...'**
  String get nbeSmsExample;

  /// No description provided for @banqueMisrSmsExample.
  ///
  /// In en, this message translates to:
  /// **'EGP 500.00 debit completed with card ending **7721...'**
  String get banqueMisrSmsExample;

  /// No description provided for @nbe.
  ///
  /// In en, this message translates to:
  /// **'NBE'**
  String get nbe;

  /// No description provided for @skipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get skipForNow;

  /// No description provided for @number.
  ///
  /// In en, this message translates to:
  /// **'Number:'**
  String get number;

  /// No description provided for @accountOrWalletName.
  ///
  /// In en, this message translates to:
  /// **'Account or Wallet Name'**
  String get accountOrWalletName;

  /// No description provided for @creditLimit.
  ///
  /// In en, this message translates to:
  /// **'Credit Limit'**
  String get creditLimit;

  /// No description provided for @eG50000.
  ///
  /// In en, this message translates to:
  /// **'e.g. 50,000'**
  String get eG50000;

  /// No description provided for @totalCreditLimitAssignedToThis.
  ///
  /// In en, this message translates to:
  /// **'Total credit limit assigned to this card by the bank.'**
  String get totalCreditLimitAssignedToThis;

  /// No description provided for @billingDay.
  ///
  /// In en, this message translates to:
  /// **'Billing Day'**
  String get billingDay;

  /// No description provided for @eG25.
  ///
  /// In en, this message translates to:
  /// **'e.g. 25'**
  String get eG25;

  /// No description provided for @monthlyDateWhenYourStatementCloses.
  ///
  /// In en, this message translates to:
  /// **'Monthly date when your statement closes and charges are calculated.'**
  String get monthlyDateWhenYourStatementCloses;

  /// No description provided for @dueDay.
  ///
  /// In en, this message translates to:
  /// **'Due Day'**
  String get dueDay;

  /// No description provided for @eG15.
  ///
  /// In en, this message translates to:
  /// **'e.g. 15'**
  String get eG15;

  /// No description provided for @monthlyDeadlineToPayBalanceAnd.
  ///
  /// In en, this message translates to:
  /// **'Monthly deadline to pay balance and avoid interest or late fees.'**
  String get monthlyDeadlineToPayBalanceAnd;

  /// No description provided for @minPayment.
  ///
  /// In en, this message translates to:
  /// **'Min Payment %'**
  String get minPayment;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'(Optional)'**
  String get optional;

  /// No description provided for @eG5.
  ///
  /// In en, this message translates to:
  /// **'e.g. 5'**
  String get eG5;

  /// No description provided for @minimumPercentageRequiredByTheBank.
  ///
  /// In en, this message translates to:
  /// **'Minimum percentage required by the bank monthly (typically 5%).'**
  String get minimumPercentageRequiredByTheBank;

  /// No description provided for @currentAvailableBalance.
  ///
  /// In en, this message translates to:
  /// **'Current Available Balance'**
  String get currentAvailableBalance;

  /// No description provided for @actualRemainingBalanceAvailableToSpend.
  ///
  /// In en, this message translates to:
  /// **'Actual remaining balance available to spend right now.'**
  String get actualRemainingBalanceAvailableToSpend;

  /// No description provided for @totalAmountInvested.
  ///
  /// In en, this message translates to:
  /// **'Total Amount Invested'**
  String get totalAmountInvested;

  /// No description provided for @totalPrincipalInvestedOrDepositedUsed.
  ///
  /// In en, this message translates to:
  /// **'Total principal invested or deposited, used to track profit/loss percentage.'**
  String get totalPrincipalInvestedOrDepositedUsed;

  /// No description provided for @howOftenDoYouWantTo.
  ///
  /// In en, this message translates to:
  /// **'How often do you want to update it?'**
  String get howOftenDoYouWantTo;

  /// No description provided for @noteOptional3.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional3;

  /// No description provided for @eGContractIdPropertyLocation.
  ///
  /// In en, this message translates to:
  /// **'e.g. Contract ID, property location, details...'**
  String get eGContractIdPropertyLocation;

  /// No description provided for @autoSelectedIcon.
  ///
  /// In en, this message translates to:
  /// **'Auto-selected icon'**
  String get autoSelectedIcon;

  /// No description provided for @tapToChangeIcon.
  ///
  /// In en, this message translates to:
  /// **'Tap to change icon'**
  String get tapToChangeIcon;

  /// No description provided for @bankOrApp2.
  ///
  /// In en, this message translates to:
  /// **'Bank or App'**
  String get bankOrApp2;

  /// No description provided for @selectBankOrIssuer.
  ///
  /// In en, this message translates to:
  /// **'Select Bank or Issuer'**
  String get selectBankOrIssuer;

  /// No description provided for @tapToChange.
  ///
  /// In en, this message translates to:
  /// **'Tap to change'**
  String get tapToChange;

  /// No description provided for @eGCibNbeBanqueMisr.
  ///
  /// In en, this message translates to:
  /// **'e.g. CIB, NBE, Banque Misr'**
  String get eGCibNbeBanqueMisr;

  /// No description provided for @eG50.
  ///
  /// In en, this message translates to:
  /// **'e.g. 50'**
  String get eG50;

  /// No description provided for @g2.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get g2;

  /// No description provided for @enterTotalWeightInGramsTo.
  ///
  /// In en, this message translates to:
  /// **'Enter total weight in grams to calculate estimated value accurately.'**
  String get enterTotalWeightInGramsTo;

  /// No description provided for @totalPurchasePrice.
  ///
  /// In en, this message translates to:
  /// **'Total Purchase Price'**
  String get totalPurchasePrice;

  /// No description provided for @enterWhatYouPaidOnThat.
  ///
  /// In en, this message translates to:
  /// **'Enter what you paid on that date'**
  String get enterWhatYouPaidOnThat;

  /// No description provided for @totalForEnteredWeight.
  ///
  /// In en, this message translates to:
  /// **'Total for entered weight'**
  String get totalForEnteredWeight;

  /// No description provided for @totalPaidForTheEnteredWeight.
  ///
  /// In en, this message translates to:
  /// **'Total paid for the entered weight. The per-gram cost is calculated automatically.'**
  String get totalPaidForTheEnteredWeight;

  /// No description provided for @accountSettings.
  ///
  /// In en, this message translates to:
  /// **'Account settings'**
  String get accountSettings;

  /// No description provided for @paidFrom.
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get paidFrom;

  /// No description provided for @notFromAnAccountDefault.
  ///
  /// In en, this message translates to:
  /// **'Not from an account (Default)'**
  String get notFromAnAccountDefault;

  /// No description provided for @purchaseCostWillBeDeductedFrom.
  ///
  /// In en, this message translates to:
  /// **'Purchase cost will be deducted from this account'**
  String get purchaseCostWillBeDeductedFrom;

  /// No description provided for @quantityAddedWithoutChangingAnyCash.
  ///
  /// In en, this message translates to:
  /// **'Quantity added without changing any cash balance'**
  String get quantityAddedWithoutChangingAnyCash;

  /// No description provided for @defaultIsExternalPurchaseNotTouching.
  ///
  /// In en, this message translates to:
  /// **'Default is external purchase not touching accounts, or link to an account to deduct cost as an asset purchase.'**
  String get defaultIsExternalPurchaseNotTouching;

  /// No description provided for @chooseTheAccountYouPaidFrom.
  ///
  /// In en, this message translates to:
  /// **'Choose the account you paid from. This won’t count as spending.'**
  String get chooseTheAccountYouPaidFrom;

  /// No description provided for @notFromAnAccount.
  ///
  /// In en, this message translates to:
  /// **'Not from an account'**
  String get notFromAnAccount;

  /// No description provided for @aGiftOrGoldYouAlready.
  ///
  /// In en, this message translates to:
  /// **'A gift, or gold you already had'**
  String get aGiftOrGoldYouAlready;

  /// No description provided for @karatPurity2.
  ///
  /// In en, this message translates to:
  /// **'Karat / Purity'**
  String get karatPurity2;

  /// No description provided for @k.
  ///
  /// In en, this message translates to:
  /// **'k'**
  String get k;

  /// No description provided for @pure.
  ///
  /// In en, this message translates to:
  /// **'Pure'**
  String get pure;

  /// No description provided for @sterling.
  ///
  /// In en, this message translates to:
  /// **'Sterling'**
  String get sterling;

  /// No description provided for @coins.
  ///
  /// In en, this message translates to:
  /// **'Coins'**
  String get coins;

  /// No description provided for @common.
  ///
  /// In en, this message translates to:
  /// **'Common'**
  String get common;

  /// No description provided for @purchaseDate.
  ///
  /// In en, this message translates to:
  /// **'Purchase date'**
  String get purchaseDate;

  /// No description provided for @purchaseDate2.
  ///
  /// In en, this message translates to:
  /// **'Purchase Date'**
  String get purchaseDate2;

  /// No description provided for @tapToSelectPurchaseDate.
  ///
  /// In en, this message translates to:
  /// **'Tap to select purchase date'**
  String get tapToSelectPurchaseDate;

  /// No description provided for @yourPurchaseDateWillBeMarked.
  ///
  /// In en, this message translates to:
  /// **'Your purchase date will be marked on the chart to track performance since that day.'**
  String get yourPurchaseDateWillBeMarked;

  /// No description provided for @autoUpdateMarketPrice.
  ///
  /// In en, this message translates to:
  /// **'Auto-update Market Price'**
  String get autoUpdateMarketPrice;

  /// No description provided for @keepTheValueInSyncWith.
  ///
  /// In en, this message translates to:
  /// **'Keep the value in sync with market prices'**
  String get keepTheValueInSyncWith;

  /// No description provided for @currentValue2.
  ///
  /// In en, this message translates to:
  /// **'Current value'**
  String get currentValue2;

  /// No description provided for @updatingPrice.
  ///
  /// In en, this message translates to:
  /// **'Updating price'**
  String get updatingPrice;

  /// No description provided for @liveMarketPrice.
  ///
  /// In en, this message translates to:
  /// **'Live market price'**
  String get liveMarketPrice;

  /// No description provided for @lastSavedPrice.
  ///
  /// In en, this message translates to:
  /// **'Last saved price'**
  String get lastSavedPrice;

  /// No description provided for @atPurchaseCost.
  ///
  /// In en, this message translates to:
  /// **'At purchase cost'**
  String get atPurchaseCost;

  /// No description provided for @calculatedFromActualPurchasePriceMarket.
  ///
  /// In en, this message translates to:
  /// **'Calculated from actual purchase price — market valuation not yet fetched'**
  String get calculatedFromActualPurchasePriceMarket;

  /// No description provided for @marketValuationUnavailableEnterPurchasePrice.
  ///
  /// In en, this message translates to:
  /// **'Market valuation unavailable — enter purchase price above'**
  String get marketValuationUnavailableEnterPurchasePrice;

  /// No description provided for @enterWeightInGramsToCalculate.
  ///
  /// In en, this message translates to:
  /// **'Enter weight in grams to calculate value'**
  String get enterWeightInGramsToCalculate;

  /// No description provided for @totalPurchaseCost.
  ///
  /// In en, this message translates to:
  /// **'Total Purchase Cost'**
  String get totalPurchaseCost;

  /// No description provided for @additionalOptions.
  ///
  /// In en, this message translates to:
  /// **'Additional Options'**
  String get additionalOptions;

  /// No description provided for @excludeFromNetWorth.
  ///
  /// In en, this message translates to:
  /// **'Exclude from Net Worth'**
  String get excludeFromNetWorth;

  /// No description provided for @excludeFromTotalBalance.
  ///
  /// In en, this message translates to:
  /// **'Exclude from Total Balance'**
  String get excludeFromTotalBalance;

  /// No description provided for @balanceWonTCountTowardYour.
  ///
  /// In en, this message translates to:
  /// **'Balance won\'t count toward your net worth on the home screen'**
  String get balanceWonTCountTowardYour;

  /// No description provided for @balanceTransactionsWonTCountToward.
  ///
  /// In en, this message translates to:
  /// **'Balance & transactions won\'t count toward your net worth'**
  String get balanceTransactionsWonTCountToward;

  /// No description provided for @autoAddInstapayTransferFee.
  ///
  /// In en, this message translates to:
  /// **'Auto-add InstaPay transfer fee'**
  String get autoAddInstapayTransferFee;

  /// No description provided for @instapayDeductsA01Fee.
  ///
  /// In en, this message translates to:
  /// **'InstaPay deducts a 0.1% fee (max 20 EGP).\n• If your bank includes this fee in the SMS amount, turn this off.\n• If your bank only shows the base transfer amount, leave this on so we auto-add the fee to match your actual deduction.'**
  String get instapayDeductsA01Fee;

  /// No description provided for @depositAtmWithdrawalsHere.
  ///
  /// In en, this message translates to:
  /// **'Deposit ATM Withdrawals Here'**
  String get depositAtmWithdrawalsHere;

  /// No description provided for @cashWithdrawalsFromBankWillAuto.
  ///
  /// In en, this message translates to:
  /// **'Cash withdrawals from bank will auto-transfer here to prevent double spending'**
  String get cashWithdrawalsFromBankWillAuto;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This Week'**
  String get thisWeek;

  /// No description provided for @allAccounts2.
  ///
  /// In en, this message translates to:
  /// **'All Accounts'**
  String get allAccounts2;

  /// No description provided for @banqueMisr2.
  ///
  /// In en, this message translates to:
  /// **'Banque Misr'**
  String get banqueMisr2;

  /// No description provided for @cashWallet2.
  ///
  /// In en, this message translates to:
  /// **'Cash Wallet'**
  String get cashWallet2;

  /// No description provided for @vodafoneCash2.
  ///
  /// In en, this message translates to:
  /// **'Vodafone Cash'**
  String get vodafoneCash2;

  /// No description provided for @cashWallet3.
  ///
  /// In en, this message translates to:
  /// **'Cash Wallet'**
  String get cashWallet3;

  /// No description provided for @lastMonth2.
  ///
  /// In en, this message translates to:
  /// **'Last Month'**
  String get lastMonth2;

  /// No description provided for @spent2.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get spent2;

  /// No description provided for @received.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get received;

  /// No description provided for @newestFirst.
  ///
  /// In en, this message translates to:
  /// **'Newest First'**
  String get newestFirst;

  /// No description provided for @oldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Oldest First'**
  String get oldestFirst;

  /// No description provided for @highestAmount.
  ///
  /// In en, this message translates to:
  /// **'Highest Amount'**
  String get highestAmount;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @filterByDate.
  ///
  /// In en, this message translates to:
  /// **'Filter by date'**
  String get filterByDate;

  /// No description provided for @upcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcoming;

  /// No description provided for @lastWeek.
  ///
  /// In en, this message translates to:
  /// **'Last Week'**
  String get lastWeek;

  /// No description provided for @earlierThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Earlier This Month'**
  String get earlierThisMonth;

  /// No description provided for @copyAmount.
  ///
  /// In en, this message translates to:
  /// **'Copy Amount'**
  String get copyAmount;

  /// No description provided for @searchResults.
  ///
  /// In en, this message translates to:
  /// **'Search Results'**
  String get searchResults;

  /// No description provided for @mostPopular2.
  ///
  /// In en, this message translates to:
  /// **'Most Popular'**
  String get mostPopular2;

  /// No description provided for @egyptianBanks.
  ///
  /// In en, this message translates to:
  /// **'Egyptian Banks'**
  String get egyptianBanks;

  /// No description provided for @fintechDigitalWallets.
  ///
  /// In en, this message translates to:
  /// **'Fintech & Digital Wallets'**
  String get fintechDigitalWallets;

  /// No description provided for @banksAroundTheWorld.
  ///
  /// In en, this message translates to:
  /// **'Banks Around the World'**
  String get banksAroundTheWorld;

  /// No description provided for @localEgyptianBanks.
  ///
  /// In en, this message translates to:
  /// **'Local Egyptian Banks'**
  String get localEgyptianBanks;

  /// No description provided for @selectBankOrApp.
  ///
  /// In en, this message translates to:
  /// **'Select Bank or App'**
  String get selectBankOrApp;

  /// No description provided for @popular2.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get popular2;

  /// No description provided for @localBanks.
  ///
  /// In en, this message translates to:
  /// **'Local Banks'**
  String get localBanks;

  /// No description provided for @fintech.
  ///
  /// In en, this message translates to:
  /// **'Fintech'**
  String get fintech;

  /// No description provided for @worldBanks.
  ///
  /// In en, this message translates to:
  /// **'World Banks'**
  String get worldBanks;

  /// No description provided for @searchByBankOrAppName.
  ///
  /// In en, this message translates to:
  /// **'Search by bank or app name...'**
  String get searchByBankOrAppName;

  /// No description provided for @trySearchingWithBankOrApp.
  ///
  /// In en, this message translates to:
  /// **'Try searching with bank or app name in Arabic or English'**
  String get trySearchingWithBankOrApp;

  /// No description provided for @selectCurrency3.
  ///
  /// In en, this message translates to:
  /// **'Select Currency'**
  String get selectCurrency3;

  /// No description provided for @searchByNameCodeOrSymbol.
  ///
  /// In en, this message translates to:
  /// **'Search by name, code, or symbol (e.g. EGP, USD)...'**
  String get searchByNameCodeOrSymbol;

  /// No description provided for @noMatchingCurrenciesFound.
  ///
  /// In en, this message translates to:
  /// **'No matching currencies found'**
  String get noMatchingCurrenciesFound;

  /// No description provided for @trySearchingWithAnotherCodeOr.
  ///
  /// In en, this message translates to:
  /// **'Try searching with another code or name'**
  String get trySearchingWithAnotherCodeOr;

  /// No description provided for @clearSearch2.
  ///
  /// In en, this message translates to:
  /// **'Clear Search'**
  String get clearSearch2;

  /// No description provided for @portfolioPnlLabel.
  ///
  /// In en, this message translates to:
  /// **'{label} · Portfolio P&L'**
  String portfolioPnlLabel(String label);

  /// No description provided for @mmfYieldPerYear.
  ///
  /// In en, this message translates to:
  /// **'Money Market Fund · {rate}% a year yield'**
  String mmfYieldPerYear(String rate);

  /// No description provided for @autoEstimatePerYear.
  ///
  /// In en, this message translates to:
  /// **'Auto-estimate: {rate}% a year'**
  String autoEstimatePerYear(String rate);

  /// No description provided for @manualUpdateReminder.
  ///
  /// In en, this message translates to:
  /// **'Manual update · Reminder: {period}'**
  String manualUpdateReminder(String period);

  /// No description provided for @certificateNamed.
  ///
  /// In en, this message translates to:
  /// **'{name} Certificate'**
  String certificateNamed(String name);

  /// No description provided for @karatLabel.
  ///
  /// In en, this message translates to:
  /// **'{karat} Karat'**
  String karatLabel(String karat);

  /// No description provided for @silverKaratLabel.
  ///
  /// In en, this message translates to:
  /// **'Silver {karat}'**
  String silverKaratLabel(String karat);

  /// No description provided for @noResultsForQuery.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String noResultsForQuery(String query);

  /// No description provided for @allAccounts3.
  ///
  /// In en, this message translates to:
  /// **'All Accounts'**
  String get allAccounts3;

  /// No description provided for @mainAccount.
  ///
  /// In en, this message translates to:
  /// **'Main Account'**
  String get mainAccount;

  /// No description provided for @egp.
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get egp;

  /// No description provided for @moneyFlow3.
  ///
  /// In en, this message translates to:
  /// **'Money Flow'**
  String get moneyFlow3;

  /// No description provided for @income4.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income4;

  /// No description provided for @netCashflow.
  ///
  /// In en, this message translates to:
  /// **'Net cashflow'**
  String get netCashflow;

  /// No description provided for @positive.
  ///
  /// In en, this message translates to:
  /// **'Positive'**
  String get positive;

  /// No description provided for @negative.
  ///
  /// In en, this message translates to:
  /// **'Negative'**
  String get negative;

  /// No description provided for @savingsRate3.
  ///
  /// In en, this message translates to:
  /// **'Savings rate'**
  String get savingsRate3;

  /// No description provided for @ofWhatYouEarned.
  ///
  /// In en, this message translates to:
  /// **'of what you earned'**
  String get ofWhatYouEarned;

  /// No description provided for @whereItGoes.
  ///
  /// In en, this message translates to:
  /// **'Where it goes'**
  String get whereItGoes;

  /// No description provided for @noExpensesRecordedForThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'No expenses recorded for this period'**
  String get noExpensesRecordedForThisPeriod;

  /// No description provided for @groups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get groups;

  /// No description provided for @ungrouped.
  ///
  /// In en, this message translates to:
  /// **'Ungrouped'**
  String get ungrouped;

  /// No description provided for @noMonthlyBudgetSet.
  ///
  /// In en, this message translates to:
  /// **'No Monthly Budget Set'**
  String get noMonthlyBudgetSet;

  /// No description provided for @setAMonthlySpendingLimitTo.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly spending limit to control your cash flow'**
  String get setAMonthlySpendingLimitTo;

  /// No description provided for @setMonthlyBudget2.
  ///
  /// In en, this message translates to:
  /// **'Set Monthly Budget'**
  String get setMonthlyBudget2;

  /// No description provided for @selectMonth2.
  ///
  /// In en, this message translates to:
  /// **'Select Month'**
  String get selectMonth2;

  /// No description provided for @enterYourTargetMonthlySpendingLimit.
  ///
  /// In en, this message translates to:
  /// **'Enter your target monthly spending limit:'**
  String get enterYourTargetMonthlySpendingLimit;

  /// No description provided for @amountEG25000.
  ///
  /// In en, this message translates to:
  /// **'Amount (e.g. 25000)'**
  String get amountEG25000;

  /// No description provided for @remove2.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove2;

  /// No description provided for @budgetRemoved.
  ///
  /// In en, this message translates to:
  /// **'Budget removed'**
  String get budgetRemoved;

  /// No description provided for @monthlyBudgetUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Monthly budget updated successfully'**
  String get monthlyBudgetUpdatedSuccessfully;

  /// No description provided for @enterYourTargetMonthlySpendingLimit2.
  ///
  /// In en, this message translates to:
  /// **'Enter your target monthly spending limit:'**
  String get enterYourTargetMonthlySpendingLimit2;

  /// No description provided for @remove3.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove3;

  /// No description provided for @netWorth.
  ///
  /// In en, this message translates to:
  /// **'Net worth'**
  String get netWorth;

  /// No description provided for @assets.
  ///
  /// In en, this message translates to:
  /// **'Assets'**
  String get assets;

  /// No description provided for @debt.
  ///
  /// In en, this message translates to:
  /// **'Debt'**
  String get debt;

  /// No description provided for @historicalChartPoint.
  ///
  /// In en, this message translates to:
  /// **'Historical chart point'**
  String get historicalChartPoint;

  /// No description provided for @totalNetWorth.
  ///
  /// In en, this message translates to:
  /// **'Total Net Worth'**
  String get totalNetWorth;

  /// No description provided for @totalOwnedAssets.
  ///
  /// In en, this message translates to:
  /// **'Total owned assets'**
  String get totalOwnedAssets;

  /// No description provided for @totalOutstandingDebt.
  ///
  /// In en, this message translates to:
  /// **'Total outstanding debt'**
  String get totalOutstandingDebt;

  /// No description provided for @thisMonth2.
  ///
  /// In en, this message translates to:
  /// **'this month'**
  String get thisMonth2;

  /// No description provided for @debtFree.
  ///
  /// In en, this message translates to:
  /// **'Debt-free'**
  String get debtFree;

  /// No description provided for @safe.
  ///
  /// In en, this message translates to:
  /// **'Safe'**
  String get safe;

  /// No description provided for @fair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get fair;

  /// No description provided for @low.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get low;

  /// No description provided for @financialRunway.
  ///
  /// In en, this message translates to:
  /// **'Financial Runway'**
  String get financialRunway;

  /// No description provided for @assetAllocation.
  ///
  /// In en, this message translates to:
  /// **'Asset Allocation'**
  String get assetAllocation;

  /// No description provided for @cashBank.
  ///
  /// In en, this message translates to:
  /// **'Cash & Bank'**
  String get cashBank;

  /// No description provided for @goldMetals.
  ///
  /// In en, this message translates to:
  /// **'Gold & Metals'**
  String get goldMetals;

  /// No description provided for @cdsYield.
  ///
  /// In en, this message translates to:
  /// **'CDs & Yield'**
  String get cdsYield;

  /// No description provided for @properties.
  ///
  /// In en, this message translates to:
  /// **'Properties'**
  String get properties;

  /// No description provided for @estimatedPassiveIncome.
  ///
  /// In en, this message translates to:
  /// **'Estimated Passive Income'**
  String get estimatedPassiveIncome;

  /// No description provided for @growYourAssetYield.
  ///
  /// In en, this message translates to:
  /// **'Grow Your Asset Yield'**
  String get growYourAssetYield;

  /// No description provided for @estimatedMonthlyCashPayoutFromBank.
  ///
  /// In en, this message translates to:
  /// **'Estimated monthly cash payout from bank certificates'**
  String get estimatedMonthlyCashPayoutFromBank;

  /// No description provided for @addCdsFundsOrGoldTo.
  ///
  /// In en, this message translates to:
  /// **'Add CDs, funds, or gold to track effortless monthly yield'**
  String get addCdsFundsOrGoldTo;

  /// No description provided for @mo.
  ///
  /// In en, this message translates to:
  /// **'mo'**
  String get mo;

  /// No description provided for @inflationHedgeGold.
  ///
  /// In en, this message translates to:
  /// **'Inflation hedge (Gold): '**
  String get inflationHedgeGold;

  /// No description provided for @debtToAssetHealth.
  ///
  /// In en, this message translates to:
  /// **'Debt-to-Asset Health'**
  String get debtToAssetHealth;

  /// No description provided for @zeroOutstandingLiabilities100DebtFree.
  ///
  /// In en, this message translates to:
  /// **'Zero outstanding liabilities — 100% debt-free'**
  String get zeroOutstandingLiabilities100DebtFree;

  /// No description provided for @nothingYouOwnIsHereYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing you own is here yet'**
  String get nothingYouOwnIsHereYet;

  /// No description provided for @anApartmentACarAFund.
  ///
  /// In en, this message translates to:
  /// **'An apartment, a car, a fund, gold or a certificate. Add it once and it counts toward your net worth, with your bank accounts.'**
  String get anApartmentACarAFund;

  /// No description provided for @addSomethingYouOwn.
  ///
  /// In en, this message translates to:
  /// **'Add something you own'**
  String get addSomethingYouOwn;

  /// No description provided for @includedAssets.
  ///
  /// In en, this message translates to:
  /// **'Included Assets'**
  String get includedAssets;

  /// No description provided for @add2.
  ///
  /// In en, this message translates to:
  /// **'+ Add'**
  String get add2;

  /// No description provided for @noDebtOrLiabilitiesRecorded.
  ///
  /// In en, this message translates to:
  /// **'No debt or liabilities recorded'**
  String get noDebtOrLiabilitiesRecorded;

  /// No description provided for @youAreCurrentlyDebtFree.
  ///
  /// In en, this message translates to:
  /// **'You are currently debt-free.'**
  String get youAreCurrentlyDebtFree;

  /// No description provided for @addCreditCardOrLiability.
  ///
  /// In en, this message translates to:
  /// **'Add credit card or liability'**
  String get addCreditCardOrLiability;

  /// No description provided for @debtLiabilities.
  ///
  /// In en, this message translates to:
  /// **'Debt & Liabilities'**
  String get debtLiabilities;

  /// No description provided for @availableNow.
  ///
  /// In en, this message translates to:
  /// **'available now'**
  String get availableNow;

  /// No description provided for @spendable.
  ///
  /// In en, this message translates to:
  /// **'SPENDABLE'**
  String get spendable;

  /// No description provided for @addAccountOrWallet.
  ///
  /// In en, this message translates to:
  /// **'Add account or wallet'**
  String get addAccountOrWallet;

  /// No description provided for @spendingBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Spending Breakdown'**
  String get spendingBreakdown;

  /// No description provided for @allAccounts4.
  ///
  /// In en, this message translates to:
  /// **'All accounts'**
  String get allAccounts4;

  /// No description provided for @totalSpent.
  ///
  /// In en, this message translates to:
  /// **'Total spent'**
  String get totalSpent;

  /// No description provided for @newGroup.
  ///
  /// In en, this message translates to:
  /// **'New Group'**
  String get newGroup;

  /// No description provided for @createAGroupToOrganizeMultiple.
  ///
  /// In en, this message translates to:
  /// **'Create a group to organize multiple categories together'**
  String get createAGroupToOrganizeMultiple;

  /// No description provided for @groupCreatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Group created successfully'**
  String get groupCreatedSuccessfully;

  /// No description provided for @groupUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Group updated successfully'**
  String get groupUpdatedSuccessfully;

  /// No description provided for @deleteGroup.
  ///
  /// In en, this message translates to:
  /// **'Delete Group'**
  String get deleteGroup;

  /// No description provided for @groupDeleted.
  ///
  /// In en, this message translates to:
  /// **'Group deleted'**
  String get groupDeleted;

  /// No description provided for @editGroup.
  ///
  /// In en, this message translates to:
  /// **'Edit Group'**
  String get editGroup;

  /// No description provided for @groupsCategories.
  ///
  /// In en, this message translates to:
  /// **'Groups & Categories'**
  String get groupsCategories;

  /// No description provided for @categories2.
  ///
  /// In en, this message translates to:
  /// **'categories'**
  String get categories2;

  /// No description provided for @noCategoriesInThisGroupYet.
  ///
  /// In en, this message translates to:
  /// **'No categories in this group yet'**
  String get noCategoriesInThisGroupYet;

  /// No description provided for @ungrouped2.
  ///
  /// In en, this message translates to:
  /// **'Ungrouped'**
  String get ungrouped2;

  /// No description provided for @chooseAnActionForThisGroup.
  ///
  /// In en, this message translates to:
  /// **'Choose an action for this group'**
  String get chooseAnActionForThisGroup;

  /// No description provided for @categoryUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Category updated successfully'**
  String get categoryUpdatedSuccessfully;

  /// No description provided for @categoryDeletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Category deleted successfully'**
  String get categoryDeletedSuccessfully;

  /// No description provided for @deleteCategory2.
  ///
  /// In en, this message translates to:
  /// **'Delete Category'**
  String get deleteCategory2;

  /// No description provided for @unused.
  ///
  /// In en, this message translates to:
  /// **'Unused'**
  String get unused;

  /// No description provided for @noBudget.
  ///
  /// In en, this message translates to:
  /// **'No budget'**
  String get noBudget;

  /// No description provided for @overBudget2.
  ///
  /// In en, this message translates to:
  /// **'Over budget'**
  String get overBudget2;

  /// No description provided for @categoryIcon.
  ///
  /// In en, this message translates to:
  /// **'Category Icon'**
  String get categoryIcon;

  /// No description provided for @editCategory.
  ///
  /// In en, this message translates to:
  /// **'Edit Category'**
  String get editCategory;

  /// No description provided for @categoryName2.
  ///
  /// In en, this message translates to:
  /// **'Category Name'**
  String get categoryName2;

  /// No description provided for @eGShoppingTransport.
  ///
  /// In en, this message translates to:
  /// **'e.g. Shopping, Transport...'**
  String get eGShoppingTransport;

  /// No description provided for @group.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get group;

  /// No description provided for @noGroup.
  ///
  /// In en, this message translates to:
  /// **'No group'**
  String get noGroup;

  /// No description provided for @groupIcon.
  ///
  /// In en, this message translates to:
  /// **'Group Icon'**
  String get groupIcon;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group Name'**
  String get groupName;

  /// No description provided for @eGDailyEssentialsFixedBills.
  ///
  /// In en, this message translates to:
  /// **'e.g. Daily Essentials, Fixed Bills...'**
  String get eGDailyEssentialsFixedBills;

  /// No description provided for @groupColor.
  ///
  /// In en, this message translates to:
  /// **'Group Color'**
  String get groupColor;

  /// No description provided for @aGroupHoldsCategoriesTogetherOn.
  ///
  /// In en, this message translates to:
  /// **'A group holds categories together. On the budgets screen, it shows the total of everything to give you a clear overview.'**
  String get aGroupHoldsCategoriesTogetherOn;

  /// No description provided for @finance.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get finance;

  /// No description provided for @food.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get food;

  /// No description provided for @transport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get transport;

  /// No description provided for @homeBills.
  ///
  /// In en, this message translates to:
  /// **'Home & Bills'**
  String get homeBills;

  /// No description provided for @shopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get shopping;

  /// No description provided for @healthGym.
  ///
  /// In en, this message translates to:
  /// **'Health & Gym'**
  String get healthGym;

  /// No description provided for @entertainment.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get entertainment;

  /// No description provided for @educationWork.
  ///
  /// In en, this message translates to:
  /// **'Education & Work'**
  String get educationWork;

  /// No description provided for @familyLife.
  ///
  /// In en, this message translates to:
  /// **'Family & Life'**
  String get familyLife;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @accountIcon2.
  ///
  /// In en, this message translates to:
  /// **'Account Icon'**
  String get accountIcon2;

  /// No description provided for @searchIcons.
  ///
  /// In en, this message translates to:
  /// **'Search icons...'**
  String get searchIcons;

  /// No description provided for @showAll.
  ///
  /// In en, this message translates to:
  /// **'Show All'**
  String get showAll;

  /// No description provided for @noMatchingIcons.
  ///
  /// In en, this message translates to:
  /// **'No matching icons'**
  String get noMatchingIcons;

  /// No description provided for @showAllIcons.
  ///
  /// In en, this message translates to:
  /// **'Show all icons'**
  String get showAllIcons;

  /// No description provided for @heyThere.
  ///
  /// In en, this message translates to:
  /// **'Hey there 👋'**
  String get heyThere;

  /// No description provided for @iMMahfaztiYourMoneyCopilot.
  ///
  /// In en, this message translates to:
  /// **'I\'m Mahfazti — your money copilot. I can dig into your spending, compare months and help you plan ahead.'**
  String get iMMahfaztiYourMoneyCopilot;

  /// No description provided for @messages.
  ///
  /// In en, this message translates to:
  /// **'messages'**
  String get messages;

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'RECENT'**
  String get recent;

  /// No description provided for @seeAll3.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll3;

  /// No description provided for @askMeAnything.
  ///
  /// In en, this message translates to:
  /// **'Ask me anything...'**
  String get askMeAnything;

  /// No description provided for @askMeAnythingAboutYourMoney.
  ///
  /// In en, this message translates to:
  /// **'Ask me anything about your money — I know your transactions, accounts, and budgets.'**
  String get askMeAnythingAboutYourMoney;

  /// No description provided for @tryNext.
  ///
  /// In en, this message translates to:
  /// **'Try next:'**
  String get tryNext;

  /// No description provided for @helpful.
  ///
  /// In en, this message translates to:
  /// **'Helpful?'**
  String get helpful;

  /// No description provided for @sayAnything.
  ///
  /// In en, this message translates to:
  /// **'Say anything...'**
  String get sayAnything;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @noSavedConversationsYet.
  ///
  /// In en, this message translates to:
  /// **'No saved conversations yet.'**
  String get noSavedConversationsYet;

  /// No description provided for @anyConversationYouStartWithThe.
  ///
  /// In en, this message translates to:
  /// **'Any conversation you start with the assistant will appear here so you can revisit it anytime.'**
  String get anyConversationYouStartWithThe;

  /// No description provided for @today2.
  ///
  /// In en, this message translates to:
  /// **'TODAY'**
  String get today2;

  /// No description provided for @earlier.
  ///
  /// In en, this message translates to:
  /// **'EARLIER'**
  String get earlier;

  /// No description provided for @holdAConversationToDeleteIt.
  ///
  /// In en, this message translates to:
  /// **'Hold a conversation to delete it.'**
  String get holdAConversationToDeleteIt;

  /// No description provided for @nameYourAssistant.
  ///
  /// In en, this message translates to:
  /// **'Name your assistant'**
  String get nameYourAssistant;

  /// No description provided for @callItWhateverYouWantIt.
  ///
  /// In en, this message translates to:
  /// **'Call it whatever you want, it will answer to it.'**
  String get callItWhateverYouWantIt;

  /// No description provided for @leaveItEmptyToGoBack.
  ///
  /// In en, this message translates to:
  /// **'Leave it empty to go back to Mahfazti AI.'**
  String get leaveItEmptyToGoBack;

  /// No description provided for @ask.
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get ask;

  /// No description provided for @selectWallet.
  ///
  /// In en, this message translates to:
  /// **'Select wallet'**
  String get selectWallet;

  /// No description provided for @pleaseSelectFinancialWalletFirst.
  ///
  /// In en, this message translates to:
  /// **'Please select a financial wallet first'**
  String get pleaseSelectFinancialWalletFirst;

  /// No description provided for @pleaseEnterValidConvertedAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid converted amount'**
  String get pleaseEnterValidConvertedAmount;

  /// No description provided for @assetLabel.
  ///
  /// In en, this message translates to:
  /// **'Asset'**
  String get assetLabel;

  /// No description provided for @selectedWallet.
  ///
  /// In en, this message translates to:
  /// **'Selected wallet'**
  String get selectedWallet;

  /// No description provided for @financialWalletRequired.
  ///
  /// In en, this message translates to:
  /// **'Financial wallet required'**
  String get financialWalletRequired;

  /// No description provided for @youWillReceiveInCurrency.
  ///
  /// In en, this message translates to:
  /// **'You\'ll receive ({currency})'**
  String youWillReceiveInCurrency(String currency);

  /// No description provided for @equivalentInCurrency.
  ///
  /// In en, this message translates to:
  /// **'Equivalent ({currency})'**
  String equivalentInCurrency(String currency);

  /// No description provided for @useMarketRate.
  ///
  /// In en, this message translates to:
  /// **'Use market rate'**
  String get useMarketRate;

  /// No description provided for @fetchingRate.
  ///
  /// In en, this message translates to:
  /// **'Fetching rate...'**
  String get fetchingRate;

  /// No description provided for @fetchingExchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Fetching exchange rate...'**
  String get fetchingExchangeRate;

  /// No description provided for @enterAmountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Enter amount'**
  String get enterAmountPrompt;

  /// No description provided for @rateCustom.
  ///
  /// In en, this message translates to:
  /// **'custom'**
  String get rateCustom;

  /// No description provided for @rateMarket.
  ///
  /// In en, this message translates to:
  /// **'market'**
  String get rateMarket;

  /// No description provided for @rateUnavailableEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Rate unavailable — enter the amount yourself'**
  String get rateUnavailableEnterAmount;

  /// No description provided for @recordValue.
  ///
  /// In en, this message translates to:
  /// **'Record value'**
  String get recordValue;

  /// No description provided for @worthNowInMahfazti.
  ///
  /// In en, this message translates to:
  /// **'Worth now in Mahfazti'**
  String get worthNowInMahfazti;

  /// No description provided for @whatIsItWorthNow.
  ///
  /// In en, this message translates to:
  /// **'What is it worth now?'**
  String get whatIsItWorthNow;

  /// No description provided for @mahfaztiRecordsDifferenceGainLoss.
  ///
  /// In en, this message translates to:
  /// **'Mahfazti records the difference as a gain or a loss, so the return stays right.'**
  String get mahfaztiRecordsDifferenceGainLoss;

  /// No description provided for @enterNewValueToCalculateGainLoss.
  ///
  /// In en, this message translates to:
  /// **'Enter the new value to calculate gain or loss'**
  String get enterNewValueToCalculateGainLoss;

  /// No description provided for @noChangeFromCurrentValue.
  ///
  /// In en, this message translates to:
  /// **'No change from current value'**
  String get noChangeFromCurrentValue;

  /// No description provided for @recordedAsGainOf.
  ///
  /// In en, this message translates to:
  /// **'Recorded as a gain of {amount} {currency}'**
  String recordedAsGainOf(String amount, String currency);

  /// No description provided for @recordedAsLossOf.
  ///
  /// In en, this message translates to:
  /// **'Recorded as a loss of {amount} {currency}'**
  String recordedAsLossOf(String amount, String currency);

  /// No description provided for @shortGainValue.
  ///
  /// In en, this message translates to:
  /// **'Gain +{amount} {currency}'**
  String shortGainValue(String amount, String currency);

  /// No description provided for @shortLossValue.
  ///
  /// In en, this message translates to:
  /// **'Loss -{amount} {currency}'**
  String shortLossValue(String amount, String currency);

  /// No description provided for @enterNewValueShort.
  ///
  /// In en, this message translates to:
  /// **'Enter new value'**
  String get enterNewValueShort;

  /// No description provided for @sameAsCurrentShort.
  ///
  /// In en, this message translates to:
  /// **'Same as current'**
  String get sameAsCurrentShort;

  /// No description provided for @differenceRecordedShort.
  ///
  /// In en, this message translates to:
  /// **'Difference is recorded as gain or loss'**
  String get differenceRecordedShort;

  /// No description provided for @enterValueToday.
  ///
  /// In en, this message translates to:
  /// **'Enter the value you would use today.'**
  String get enterValueToday;

  /// No description provided for @changeFromCurrentValue.
  ///
  /// In en, this message translates to:
  /// **'CHANGE FROM CURRENT VALUE'**
  String get changeFromCurrentValue;

  /// No description provided for @asOfDate.
  ///
  /// In en, this message translates to:
  /// **'As of {date}'**
  String asOfDate(String date);

  /// No description provided for @updatesAssetNotCashBalance.
  ///
  /// In en, this message translates to:
  /// **'Updates this asset, not your cash balance'**
  String get updatesAssetNotCashBalance;

  /// No description provided for @valueGain.
  ///
  /// In en, this message translates to:
  /// **'Value gain'**
  String get valueGain;

  /// No description provided for @valueLoss.
  ///
  /// In en, this message translates to:
  /// **'Value loss'**
  String get valueLoss;

  /// No description provided for @unchangedValuation.
  ///
  /// In en, this message translates to:
  /// **'No value change'**
  String get unchangedValuation;

  /// No description provided for @recordedValue.
  ///
  /// In en, this message translates to:
  /// **'Recorded value'**
  String get recordedValue;

  /// No description provided for @suggestionFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get suggestionFuel;

  /// No description provided for @suggestionMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get suggestionMaintenance;

  /// No description provided for @suggestionCarWash.
  ///
  /// In en, this message translates to:
  /// **'Car wash'**
  String get suggestionCarWash;

  /// No description provided for @suggestionInsurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get suggestionInsurance;

  /// No description provided for @suggestionParking.
  ///
  /// In en, this message translates to:
  /// **'Parking & Tolls'**
  String get suggestionParking;

  /// No description provided for @suggestionRideShare.
  ///
  /// In en, this message translates to:
  /// **'Ride-share'**
  String get suggestionRideShare;

  /// No description provided for @suggestionMonthlyRent.
  ///
  /// In en, this message translates to:
  /// **'Monthly rent'**
  String get suggestionMonthlyRent;

  /// No description provided for @suggestionUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get suggestionUtilities;

  /// No description provided for @suggestionSupplies.
  ///
  /// In en, this message translates to:
  /// **'Supplies'**
  String get suggestionSupplies;

  /// No description provided for @suggestionSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get suggestionSales;

  /// No description provided for @arrangeAccounts.
  ///
  /// In en, this message translates to:
  /// **'Arrange accounts'**
  String get arrangeAccounts;

  /// No description provided for @insufficientBalanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Insufficient balance'**
  String get insufficientBalanceTitle;

  /// No description provided for @insufficientBalanceMessage.
  ///
  /// In en, this message translates to:
  /// **'Your {account} balance is {balance}, which is less than {amount}. Would you like to set its balance?'**
  String insufficientBalanceMessage(
    String account,
    String balance,
    String amount,
  );

  /// No description provided for @setBalance.
  ///
  /// In en, this message translates to:
  /// **'Set balance'**
  String get setBalance;

  /// No description provided for @enterCurrentWalletBalance.
  ///
  /// In en, this message translates to:
  /// **'Enter the actual balance in this account.'**
  String get enterCurrentWalletBalance;

  /// No description provided for @howMuchDidYouSellItFor.
  ///
  /// In en, this message translates to:
  /// **'How much did you sell it for?'**
  String get howMuchDidYouSellItFor;

  /// No description provided for @enterFinalSalePriceToTransfer.
  ///
  /// In en, this message translates to:
  /// **'Enter the final sale price to transfer proceeds.'**
  String get enterFinalSalePriceToTransfer;

  /// No description provided for @netProfitLoss.
  ///
  /// In en, this message translates to:
  /// **'NET PROFIT / LOSS'**
  String get netProfitLoss;

  /// No description provided for @depositProceedsTo.
  ///
  /// In en, this message translates to:
  /// **'Deposit proceeds to'**
  String get depositProceedsTo;

  /// No description provided for @transfersSaleProceedsToWallet.
  ///
  /// In en, this message translates to:
  /// **'Transfers sale proceeds to the selected wallet'**
  String get transfersSaleProceedsToWallet;

  /// No description provided for @confirmSellTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Asset Sale'**
  String get confirmSellTitle;

  /// No description provided for @confirmSellMessage.
  ///
  /// In en, this message translates to:
  /// **'Sell {asset} for {salePrice} and deposit {proceeds} into {wallet}?'**
  String confirmSellMessage(
    String asset,
    String salePrice,
    String proceeds,
    String wallet,
  );

  /// No description provided for @sellAction.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get sellAction;

  /// No description provided for @amountEnteringWallet.
  ///
  /// In en, this message translates to:
  /// **'Amount entering wallet'**
  String get amountEnteringWallet;

  /// No description provided for @costBasisUnavailableNotice.
  ///
  /// In en, this message translates to:
  /// **'Purchase price / cost basis not recorded — realized profit/loss unavailable.'**
  String get costBasisUnavailableNotice;

  /// No description provided for @pleaseSelectReceivingWallet.
  ///
  /// In en, this message translates to:
  /// **'Please select a receiving financial wallet.'**
  String get pleaseSelectReceivingWallet;

  /// No description provided for @transferNamedValueToDefaultWallet.
  ///
  /// In en, this message translates to:
  /// **'Transfer {value} to {wallet} then delete'**
  String transferNamedValueToDefaultWallet(String value, String wallet);

  /// No description provided for @goneDeleteOnly.
  ///
  /// In en, this message translates to:
  /// **'Gone, delete only'**
  String get goneDeleteOnly;

  /// No description provided for @cannotTransferZeroValue.
  ///
  /// In en, this message translates to:
  /// **'Asset current value is zero. Choose \'Gone, delete only\' to remove it.'**
  String get cannotTransferZeroValue;

  /// No description provided for @noEligibleDefaultWallet.
  ///
  /// In en, this message translates to:
  /// **'No eligible default financial wallet found. Please set a main wallet or sell the asset manually.'**
  String get noEligibleDefaultWallet;

  /// No description provided for @activeAccountsTab.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeAccountsTab;

  /// No description provided for @archivedAccountsTab.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archivedAccountsTab;

  /// No description provided for @statusSold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get statusSold;

  /// No description provided for @statusRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get statusRemoved;

  /// No description provided for @soldOnDate.
  ///
  /// In en, this message translates to:
  /// **'Sold on {date}'**
  String soldOnDate(String date);

  /// No description provided for @removedOnDate.
  ///
  /// In en, this message translates to:
  /// **'Removed on {date}'**
  String removedOnDate(String date);

  /// No description provided for @realizedProfitLoss.
  ///
  /// In en, this message translates to:
  /// **'Realized profit / loss'**
  String get realizedProfitLoss;

  /// No description provided for @proceedsReceived.
  ///
  /// In en, this message translates to:
  /// **'Proceeds received'**
  String get proceedsReceived;

  /// No description provided for @salePriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Sale price'**
  String get salePriceLabel;

  /// No description provided for @noArchivedAccounts.
  ///
  /// In en, this message translates to:
  /// **'No archived accounts yet'**
  String get noArchivedAccounts;

  /// No description provided for @archivedReadOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'Archived asset — read-only history'**
  String get archivedReadOnlyNotice;

  /// No description provided for @viewAssetDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'View asset details'**
  String get viewAssetDetailsLabel;

  /// No description provided for @exchangeRateUnavailableForConversion.
  ///
  /// In en, this message translates to:
  /// **'Exchange rate unavailable between {from} and {to}. Use \'Sell asset\' to enter proceeds or rate.'**
  String exchangeRateUnavailableForConversion(String from, String to);

  /// No description provided for @confirmUndoAssetSaleTransaction.
  ///
  /// In en, this message translates to:
  /// **'Deleting \"{title}\" will undo the asset sale, deduct the saved proceeds from your wallet, and restore the asset to active.'**
  String confirmUndoAssetSaleTransaction(String title);

  /// No description provided for @deleteAlertFxPreview.
  ///
  /// In en, this message translates to:
  /// **'Asset value: {assetValue}\nExchange rate: {rate}\nWill enter {wallet}: {proceeds}'**
  String deleteAlertFxPreview(
    String assetValue,
    String rate,
    String proceeds,
    String wallet,
  );

  /// No description provided for @howMuchDidYouPayLabel.
  ///
  /// In en, this message translates to:
  /// **'How much did you pay?'**
  String get howMuchDidYouPayLabel;

  /// No description provided for @requiredForWalletPayment.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredForWalletPayment;

  /// No description provided for @leaveBlankIfUnknownPurchaseCost.
  ///
  /// In en, this message translates to:
  /// **'Leave blank if unknown — it won\'t be inferred from current value.'**
  String get leaveBlankIfUnknownPurchaseCost;

  /// No description provided for @willDeductAmountFromWallet.
  ///
  /// In en, this message translates to:
  /// **'Will deduct {amount} from {wallet}'**
  String willDeductAmountFromWallet(String amount, String wallet);

  /// No description provided for @pleaseEnterPaidPurchaseAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter the actual amount paid from the selected wallet.'**
  String get pleaseEnterPaidPurchaseAmount;

  /// No description provided for @spendableLabel.
  ///
  /// In en, this message translates to:
  /// **'Spendable'**
  String get spendableLabel;

  /// No description provided for @investedLabel.
  ///
  /// In en, this message translates to:
  /// **'Invested'**
  String get investedLabel;

  /// No description provided for @viewAllAccounts.
  ///
  /// In en, this message translates to:
  /// **'View all accounts'**
  String get viewAllAccounts;

  /// No description provided for @addAccountLower.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addAccountLower;

  /// No description provided for @sourceInsufficientForAdjustment.
  ///
  /// In en, this message translates to:
  /// **'The source account does not have enough balance.'**
  String get sourceInsufficientForAdjustment;

  /// No description provided for @sourceOutsideAccounts.
  ///
  /// In en, this message translates to:
  /// **'Source: outside your accounts'**
  String get sourceOutsideAccounts;

  /// No description provided for @outsideYourAccounts.
  ///
  /// In en, this message translates to:
  /// **'Outside your accounts'**
  String get outsideYourAccounts;

  /// No description provided for @unknownLabel.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknownLabel;

  /// No description provided for @offlineLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Offline · Last updated: {time}'**
  String offlineLastUpdated(String time);

  /// No description provided for @partialDataLabel.
  ///
  /// In en, this message translates to:
  /// **'Partial data'**
  String get partialDataLabel;

  /// No description provided for @partialDataWithCurrencies.
  ///
  /// In en, this message translates to:
  /// **'Partial data ({currencies})'**
  String partialDataWithCurrencies(String currencies);

  /// No description provided for @otherAccounts.
  ///
  /// In en, this message translates to:
  /// **'Other accounts'**
  String get otherAccounts;

  /// No description provided for @allTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get allTimeLabel;

  /// No description provided for @allAccountsLabel.
  ///
  /// In en, this message translates to:
  /// **'All Accounts'**
  String get allAccountsLabel;

  /// No description provided for @selectedAccountLabel.
  ///
  /// In en, this message translates to:
  /// **'Selected Account'**
  String get selectedAccountLabel;

  /// No description provided for @categoryFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Category filter'**
  String get categoryFilterLabel;

  /// No description provided for @balanceAdjustmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Balance Adjustment'**
  String get balanceAdjustmentTitle;

  /// No description provided for @balanceAdjustmentCategory.
  ///
  /// In en, this message translates to:
  /// **'Balance adjustment'**
  String get balanceAdjustmentCategory;

  /// No description provided for @initialBalanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Initial Balance'**
  String get initialBalanceTitle;

  /// No description provided for @offlineCannotModifyTransactions.
  ///
  /// In en, this message translates to:
  /// **'Cannot edit or delete transactions while offline.'**
  String get offlineCannotModifyTransactions;

  /// No description provided for @deleteAdjustmentWithSourceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Deleting this entry removes the amount from the new account and returns it to the source account. Continue?'**
  String get deleteAdjustmentWithSourceConfirm;

  /// No description provided for @deleteAdjustmentConfirm.
  ///
  /// In en, this message translates to:
  /// **'Deleting this entry reverses its effect on the account balance. Continue?'**
  String get deleteAdjustmentConfirm;

  /// No description provided for @feeLabel.
  ///
  /// In en, this message translates to:
  /// **'Fee'**
  String get feeLabel;

  /// No description provided for @howItsDoing.
  ///
  /// In en, this message translates to:
  /// **'How it\'s doing'**
  String get howItsDoing;

  /// No description provided for @couldNotLoadAssetPerformance.
  ///
  /// In en, this message translates to:
  /// **'Could not load asset performance'**
  String get couldNotLoadAssetPerformance;

  /// No description provided for @noValuationYet.
  ///
  /// In en, this message translates to:
  /// **'No valuation yet'**
  String get noValuationYet;

  /// No description provided for @currentValueLabel.
  ///
  /// In en, this message translates to:
  /// **'Current value'**
  String get currentValueLabel;

  /// No description provided for @assetReturnLabel.
  ///
  /// In en, this message translates to:
  /// **'Asset return'**
  String get assetReturnLabel;

  /// No description provided for @netAssetReturnLabel.
  ///
  /// In en, this message translates to:
  /// **'Net asset return'**
  String get netAssetReturnLabel;

  /// No description provided for @fromInvestedBasis.
  ///
  /// In en, this message translates to:
  /// **'From {amount} invested'**
  String fromInvestedBasis(String amount);

  /// No description provided for @marketChangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Market change'**
  String get marketChangeLabel;

  /// No description provided for @vsInvestedCapitalPct.
  ///
  /// In en, this message translates to:
  /// **'vs invested capital ({pct})'**
  String vsInvestedCapitalPct(String pct);

  /// No description provided for @netOperatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Net operating'**
  String get netOperatingLabel;

  /// No description provided for @lastValuationPrefix.
  ///
  /// In en, this message translates to:
  /// **'Last valuation: {date}'**
  String lastValuationPrefix(String date);

  /// No description provided for @estimatedAnnualYield.
  ///
  /// In en, this message translates to:
  /// **'Estimated annual yield'**
  String get estimatedAnnualYield;

  /// No description provided for @estimatedYieldNotSet.
  ///
  /// In en, this message translates to:
  /// **'Estimated yield not set'**
  String get estimatedYieldNotSet;

  /// No description provided for @inOutHiddenMask.
  ///
  /// In en, this message translates to:
  /// **'In ••• · Out •••'**
  String get inOutHiddenMask;

  /// No description provided for @noUpdatedAssetValueYet.
  ///
  /// In en, this message translates to:
  /// **'No updated value recorded for this asset yet'**
  String get noUpdatedAssetValueYet;

  /// No description provided for @periodUpper.
  ///
  /// In en, this message translates to:
  /// **'PERIOD'**
  String get periodUpper;

  /// No description provided for @availableCreditUpper.
  ///
  /// In en, this message translates to:
  /// **'AVAILABLE CREDIT'**
  String get availableCreditUpper;

  /// No description provided for @youOweUpper.
  ///
  /// In en, this message translates to:
  /// **'YOU OWE'**
  String get youOweUpper;

  /// No description provided for @youOwePrefix.
  ///
  /// In en, this message translates to:
  /// **'You owe: '**
  String get youOwePrefix;

  /// No description provided for @capitalLabel.
  ///
  /// In en, this message translates to:
  /// **'Capital'**
  String get capitalLabel;

  /// No description provided for @cardDetailsAndBills.
  ///
  /// In en, this message translates to:
  /// **'Card details & bills'**
  String get cardDetailsAndBills;

  /// No description provided for @availableCreditLabel.
  ///
  /// In en, this message translates to:
  /// **'Available credit'**
  String get availableCreditLabel;

  /// No description provided for @maturedActionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Matured — Action needed'**
  String get maturedActionNeeded;

  /// No description provided for @incompleteValuationLabel.
  ///
  /// In en, this message translates to:
  /// **'-- · Incomplete'**
  String get incompleteValuationLabel;

  /// No description provided for @categoryChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Category changes'**
  String get categoryChangesTitle;

  /// No description provided for @paydayTitle.
  ///
  /// In en, this message translates to:
  /// **'Payday'**
  String get paydayTitle;

  /// No description provided for @touchAndHoldToRemoveWidget.
  ///
  /// In en, this message translates to:
  /// **'Touch and hold a widget on your wallet to remove it.'**
  String get touchAndHoldToRemoveWidget;

  /// No description provided for @dragAccountsToReorder.
  ///
  /// In en, this message translates to:
  /// **'Drag accounts up or down to customize their order on Home.'**
  String get dragAccountsToReorder;

  /// No description provided for @noActiveAccounts.
  ///
  /// In en, this message translates to:
  /// **'No active accounts'**
  String get noActiveAccounts;

  /// No description provided for @notYetLabel.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get notYetLabel;

  /// No description provided for @wasUpper.
  ///
  /// In en, this message translates to:
  /// **'WAS'**
  String get wasUpper;

  /// No description provided for @nowUpper.
  ///
  /// In en, this message translates to:
  /// **'NOW'**
  String get nowUpper;

  /// No description provided for @needsLastPeriodToCompare.
  ///
  /// In en, this message translates to:
  /// **'Needs last period to compare with'**
  String get needsLastPeriodToCompare;

  /// No description provided for @moreThanLastMonth.
  ///
  /// In en, this message translates to:
  /// **'more than last month'**
  String get moreThanLastMonth;

  /// No description provided for @lessThanLastMonth.
  ///
  /// In en, this message translates to:
  /// **'less than last month'**
  String get lessThanLastMonth;

  /// No description provided for @paydayToday.
  ///
  /// In en, this message translates to:
  /// **'Payday today'**
  String get paydayToday;

  /// No description provided for @paydayTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Payday tomorrow'**
  String get paydayTomorrow;

  /// No description provided for @addIncomeShort.
  ///
  /// In en, this message translates to:
  /// **'Add income'**
  String get addIncomeShort;

  /// No description provided for @addSalaryPrompt.
  ///
  /// In en, this message translates to:
  /// **'Add your salary and anything else that arri...'**
  String get addSalaryPrompt;

  /// No description provided for @goalsTitle.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get goalsTitle;

  /// No description provided for @startOneLabel.
  ///
  /// In en, this message translates to:
  /// **'Start one'**
  String get startOneLabel;

  /// No description provided for @creditLimitLabel.
  ///
  /// In en, this message translates to:
  /// **'Credit Limit'**
  String get creditLimitLabel;

  /// No description provided for @fundingSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Funding source'**
  String get fundingSourceLabel;

  /// No description provided for @trackAnInstallment.
  ///
  /// In en, this message translates to:
  /// **'Track an installment'**
  String get trackAnInstallment;

  /// No description provided for @updateAvailableCreditLabel.
  ///
  /// In en, this message translates to:
  /// **'Update available credit'**
  String get updateAvailableCreditLabel;

  /// No description provided for @paymentDueLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment due'**
  String get paymentDueLabel;

  /// No description provided for @billDayLabel.
  ///
  /// In en, this message translates to:
  /// **'Bill day'**
  String get billDayLabel;

  /// No description provided for @minimumPaymentPct.
  ///
  /// In en, this message translates to:
  /// **'Minimum payment (%)'**
  String get minimumPaymentPct;

  /// No description provided for @noAccountLabel.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noAccountLabel;

  /// No description provided for @topUpLabel.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUpLabel;

  /// No description provided for @withdrawCapitalShort.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdrawCapitalShort;

  /// No description provided for @adjustmentFixedNotice.
  ///
  /// In en, this message translates to:
  /// **'Adjustment amounts are fixed. Delete and readjust to change the amount.'**
  String get adjustmentFixedNotice;

  /// No description provided for @recoverableCapital.
  ///
  /// In en, this message translates to:
  /// **'Recoverable capital'**
  String get recoverableCapital;

  /// No description provided for @paidFromLabel.
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get paidFromLabel;

  /// No description provided for @dayLabel.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get dayLabel;

  /// No description provided for @creditLimitUpper.
  ///
  /// In en, this message translates to:
  /// **'CREDIT LIMIT'**
  String get creditLimitUpper;

  /// No description provided for @owedLabel.
  ///
  /// In en, this message translates to:
  /// **'Owed'**
  String get owedLabel;

  /// No description provided for @paymentDueUpper.
  ///
  /// In en, this message translates to:
  /// **'PAYMENT DUE'**
  String get paymentDueUpper;

  /// No description provided for @billDayUpper.
  ///
  /// In en, this message translates to:
  /// **'BILL DAY'**
  String get billDayUpper;

  /// No description provided for @paidFromUpper.
  ///
  /// In en, this message translates to:
  /// **'PAID FROM'**
  String get paidFromUpper;

  /// No description provided for @availableCreditRightNowUpper.
  ///
  /// In en, this message translates to:
  /// **'AVAILABLE CREDIT RIGHT NOW'**
  String get availableCreditRightNowUpper;

  /// No description provided for @youOweLabel.
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get youOweLabel;

  /// No description provided for @cannotDeleteAccountOffline.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete account while offline.'**
  String get cannotDeleteAccountOffline;

  /// No description provided for @cannotEditAccountOffline.
  ///
  /// In en, this message translates to:
  /// **'Cannot edit account while offline.'**
  String get cannotEditAccountOffline;

  /// No description provided for @cannotUpdateCreditOffline.
  ///
  /// In en, this message translates to:
  /// **'Cannot update available credit while offline.'**
  String get cannotUpdateCreditOffline;

  /// No description provided for @availableCreditExceedsLimit.
  ///
  /// In en, this message translates to:
  /// **'Available credit cannot exceed your credit limit'**
  String get availableCreditExceedsLimit;

  /// No description provided for @enterValidCreditLimit.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid credit limit greater than 0'**
  String get enterValidCreditLimit;

  /// No description provided for @enterValidDayRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid day between 1 and 31'**
  String get enterValidDayRange;

  /// No description provided for @enterValidPercentageRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid percentage between 0 and 100'**
  String get enterValidPercentageRange;

  /// No description provided for @chooseSourceAndDestAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose a source and destination account.'**
  String get chooseSourceAndDestAccount;

  /// No description provided for @convertToCreditCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Convert to Credit Card'**
  String get convertToCreditCardTitle;

  /// No description provided for @currentlySelectedLabel.
  ///
  /// In en, this message translates to:
  /// **'Currently selected'**
  String get currentlySelectedLabel;

  /// No description provided for @noMatchingAccounts.
  ///
  /// In en, this message translates to:
  /// **'No matching accounts'**
  String get noMatchingAccounts;

  /// No description provided for @noSavedCategoriesOffline.
  ///
  /// In en, this message translates to:
  /// **'No saved categories available offline'**
  String get noSavedCategoriesOffline;

  /// No description provided for @searchByNameOrCurrency.
  ///
  /// In en, this message translates to:
  /// **'Search by name or currency...'**
  String get searchByNameOrCurrency;

  /// No description provided for @usualPaymentAccountHint.
  ///
  /// In en, this message translates to:
  /// **'The account you usually pay this card from'**
  String get usualPaymentAccountHint;

  /// No description provided for @transactionsRemainUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Transactions remain unchanged'**
  String get transactionsRemainUnchanged;

  /// No description provided for @uncategorizedUpper.
  ///
  /// In en, this message translates to:
  /// **'UNCATEGORIZED'**
  String get uncategorizedUpper;

  /// No description provided for @enterACertificatePrincipalGreater.
  ///
  /// In en, this message translates to:
  /// **'Enter a certificate principal greater than zero.'**
  String get enterACertificatePrincipalGreater;

  /// No description provided for @enterAValidAnnualYield.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid annual yield rate between 0 and 100%.'**
  String get enterAValidAnnualYield;

  /// No description provided for @selectALiquidFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'Select a liquid financial account to receive payouts.'**
  String get selectALiquidFinancialAccount;

  /// No description provided for @selectTheSourceAccountTo.
  ///
  /// In en, this message translates to:
  /// **'Select the source account to fund this certificate.'**
  String get selectTheSourceAccountTo;

  /// No description provided for @exchangeRateIsUnavailableEnter.
  ///
  /// In en, this message translates to:
  /// **'Exchange rate is unavailable. Enter a valid exchange rate.'**
  String get exchangeRateIsUnavailableEnter;

  /// No description provided for @sourceMaturedCertificateDoesNot.
  ///
  /// In en, this message translates to:
  /// **'Source matured certificate does not have enough principal balance.'**
  String get sourceMaturedCertificateDoesNot;

  /// No description provided for @creditLimitCannotBeNegative.
  ///
  /// In en, this message translates to:
  /// **'Credit limit cannot be negative.'**
  String get creditLimitCannotBeNegative;

  /// No description provided for @availableCreditCannotBeNegative.
  ///
  /// In en, this message translates to:
  /// **'Available credit cannot be negative.'**
  String get availableCreditCannotBeNegative;

  /// No description provided for @pleaseEnterTheCreditLimit.
  ///
  /// In en, this message translates to:
  /// **'Please enter the credit limit first.'**
  String get pleaseEnterTheCreditLimit;

  /// No description provided for @availableCreditCannotExceedThe.
  ///
  /// In en, this message translates to:
  /// **'Available credit cannot exceed the credit limit.'**
  String get availableCreditCannotExceedThe;

  /// No description provided for @chooseASourceAccountIn.
  ///
  /// In en, this message translates to:
  /// **'Choose a source account in the same currency.'**
  String get chooseASourceAccountIn;

  /// No description provided for @theSourceAccountDoesNot.
  ///
  /// In en, this message translates to:
  /// **'The source account does not have enough balance.'**
  String get theSourceAccountDoesNot;

  /// No description provided for @enterAValidTargetSavings.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid target savings goal greater than zero.'**
  String get enterAValidTargetSavings;

  /// No description provided for @enterAValidAnnualYield2.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid annual yield rate between 0 and 100'**
  String get enterAValidAnnualYield2;

  /// No description provided for @thisRateIsAnEstimated.
  ///
  /// In en, this message translates to:
  /// **'This rate is an estimated yield for display only—it does not create income or increase your balance automatically.'**
  String get thisRateIsAnEstimated;

  /// No description provided for @noteTheEstimatedFigureRecalculates.
  ///
  /// In en, this message translates to:
  /// **'Note: The estimated figure recalculates over time and is shown separately—it never changes your recorded account value or net worth automatically. Actual updates happen via \"Record value\" or a capital movement.'**
  String get noteTheEstimatedFigureRecalculates;

  /// No description provided for @moneyMarketFundEstYield.
  ///
  /// In en, this message translates to:
  /// **'Money Market Fund · Est. yield not set'**
  String get moneyMarketFundEstYield;

  /// No description provided for @startingBalanceSourceOptional.
  ///
  /// In en, this message translates to:
  /// **'Starting balance source (optional)'**
  String get startingBalanceSourceOptional;

  /// No description provided for @balanceFromOutsideYourAccounts.
  ///
  /// In en, this message translates to:
  /// **'Balance from outside your accounts'**
  String get balanceFromOutsideYourAccounts;

  /// No description provided for @targetDateOptional.
  ///
  /// In en, this message translates to:
  /// **'Target date (optional)'**
  String get targetDateOptional;

  /// No description provided for @principalAmount.
  ///
  /// In en, this message translates to:
  /// **'Principal amount'**
  String get principalAmount;

  /// No description provided for @annualYieldRate.
  ///
  /// In en, this message translates to:
  /// **'Annual yield rate (%)'**
  String get annualYieldRate;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @firstPayoutDate.
  ///
  /// In en, this message translates to:
  /// **'First payout date'**
  String get firstPayoutDate;

  /// No description provided for @setAnEndDate.
  ///
  /// In en, this message translates to:
  /// **'Set an end date'**
  String get setAnEndDate;

  /// No description provided for @maturityEndDate.
  ///
  /// In en, this message translates to:
  /// **'Maturity / end date'**
  String get maturityEndDate;

  /// No description provided for @payoutFrequency.
  ///
  /// In en, this message translates to:
  /// **'Payout frequency'**
  String get payoutFrequency;

  /// No description provided for @autoAddIncomeOnSchedule.
  ///
  /// In en, this message translates to:
  /// **'Auto-add income on schedule'**
  String get autoAddIncomeOnSchedule;

  /// No description provided for @addsYieldToTheDeposit.
  ///
  /// In en, this message translates to:
  /// **'Adds yield to the deposit account on each due date.'**
  String get addsYieldToTheDeposit;

  /// No description provided for @depositAccountForPayouts.
  ///
  /// In en, this message translates to:
  /// **'Deposit account for payouts'**
  String get depositAccountForPayouts;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @depositAccount.
  ///
  /// In en, this message translates to:
  /// **'Deposit account'**
  String get depositAccount;

  /// No description provided for @addALiquidAccountFirst.
  ///
  /// In en, this message translates to:
  /// **'Add a liquid account first'**
  String get addALiquidAccountFirst;

  /// No description provided for @choosePayoutAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose payout account'**
  String get choosePayoutAccount;

  /// No description provided for @wherePeriodicPayoutsWillBe.
  ///
  /// In en, this message translates to:
  /// **'Where periodic payouts will be deposited'**
  String get wherePeriodicPayoutsWillBe;

  /// No description provided for @whereDidThePrincipalCome.
  ///
  /// In en, this message translates to:
  /// **'Where did the principal come from?'**
  String get whereDidThePrincipalCome;

  /// No description provided for @alreadyInBank.
  ///
  /// In en, this message translates to:
  /// **'Already in bank'**
  String get alreadyInBank;

  /// No description provided for @fromMyAccount.
  ///
  /// In en, this message translates to:
  /// **'From my account'**
  String get fromMyAccount;

  /// No description provided for @noWalletWillBeDeducted.
  ///
  /// In en, this message translates to:
  /// **'No wallet will be deducted — make sure it is not counted elsewhere.'**
  String get noWalletWillBeDeducted;

  /// No description provided for @sourceAccount.
  ///
  /// In en, this message translates to:
  /// **'Source account'**
  String get sourceAccount;

  /// No description provided for @selectSourceAccount.
  ///
  /// In en, this message translates to:
  /// **'Select source account'**
  String get selectSourceAccount;

  /// No description provided for @couldNotFetchRateAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch rate automatically — enter manually'**
  String get couldNotFetchRateAutomatically;

  /// No description provided for @certificatePreview.
  ///
  /// In en, this message translates to:
  /// **'Certificate preview'**
  String get certificatePreview;

  /// No description provided for @principal.
  ///
  /// In en, this message translates to:
  /// **'Principal'**
  String get principal;

  /// No description provided for @expectedPayout.
  ///
  /// In en, this message translates to:
  /// **'Expected payout'**
  String get expectedPayout;

  /// No description provided for @firstExpectedPayout.
  ///
  /// In en, this message translates to:
  /// **'First expected payout'**
  String get firstExpectedPayout;

  /// No description provided for @maturityDate.
  ///
  /// In en, this message translates to:
  /// **'Maturity date'**
  String get maturityDate;

  /// No description provided for @depositAccount2.
  ///
  /// In en, this message translates to:
  /// **'Deposit account'**
  String get depositAccount2;

  /// No description provided for @capitalTransfer.
  ///
  /// In en, this message translates to:
  /// **'Capital transfer'**
  String get capitalTransfer;

  /// No description provided for @netWorthImpact0.
  ///
  /// In en, this message translates to:
  /// **'Net worth impact: 0'**
  String get netWorthImpact0;

  /// No description provided for @netWorthImpact.
  ///
  /// In en, this message translates to:
  /// **'Net worth impact'**
  String get netWorthImpact;

  /// No description provided for @whichAccountDoYouUsually.
  ///
  /// In en, this message translates to:
  /// **'Which account do you usually pay this card from?'**
  String get whichAccountDoYouUsually;

  /// No description provided for @defaultPaymentAccount.
  ///
  /// In en, this message translates to:
  /// **'Default payment account'**
  String get defaultPaymentAccount;

  /// No description provided for @skipForNow2.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get skipForNow2;

  /// No description provided for @noCashBankOrE.
  ///
  /// In en, this message translates to:
  /// **'No cash, bank, or e-wallet accounts available yet — you can skip for now.'**
  String get noCashBankOrE;

  /// No description provided for @selectingAnAccountOnlyPre.
  ///
  /// In en, this message translates to:
  /// **'Selecting an account only pre-fills Pay card and deducts nothing now.'**
  String get selectingAnAccountOnlyPre;

  /// No description provided for @startingBalanceSource.
  ///
  /// In en, this message translates to:
  /// **'Starting balance source'**
  String get startingBalanceSource;

  /// No description provided for @chooseAnExistingAccountIf.
  ///
  /// In en, this message translates to:
  /// **'Choose an existing account if the opening balance comes from it.'**
  String get chooseAnExistingAccountIf;

  /// No description provided for @noDeductionFromAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'No deduction from another account'**
  String get noDeductionFromAnotherAccount;

  /// No description provided for @applyToWhichMonths.
  ///
  /// In en, this message translates to:
  /// **'Apply to which months?'**
  String get applyToWhichMonths;

  /// No description provided for @chooseWhetherThisLimitApplies.
  ///
  /// In en, this message translates to:
  /// **'Choose whether this limit applies only this month or to future months too.'**
  String get chooseWhetherThisLimitApplies;

  /// No description provided for @thisMonthOnly.
  ///
  /// In en, this message translates to:
  /// **'This month only'**
  String get thisMonthOnly;

  /// No description provided for @fromNowOn.
  ///
  /// In en, this message translates to:
  /// **'From now on'**
  String get fromNowOn;

  /// No description provided for @chooseWhetherThisChangeIs.
  ///
  /// In en, this message translates to:
  /// **'Choose whether this change is temporary or ongoing'**
  String get chooseWhetherThisChangeIs;

  /// No description provided for @appliesThisLimitToThis.
  ///
  /// In en, this message translates to:
  /// **'Applies this limit to this month and every month ahead'**
  String get appliesThisLimitToThis;

  /// No description provided for @exceedsGroupBudget.
  ///
  /// In en, this message translates to:
  /// **'Exceeds group budget'**
  String get exceedsGroupBudget;

  /// No description provided for @budgetRemoved2.
  ///
  /// In en, this message translates to:
  /// **'Budget removed'**
  String get budgetRemoved2;

  /// No description provided for @categoryRemovedFromGroup.
  ///
  /// In en, this message translates to:
  /// **'Category removed from group'**
  String get categoryRemovedFromGroup;

  /// No description provided for @categoryMovedToGroup.
  ///
  /// In en, this message translates to:
  /// **'Category moved to group'**
  String get categoryMovedToGroup;

  /// No description provided for @moveToGroup.
  ///
  /// In en, this message translates to:
  /// **'Move to group'**
  String get moveToGroup;

  /// No description provided for @removeLimit.
  ///
  /// In en, this message translates to:
  /// **'Remove limit'**
  String get removeLimit;

  /// No description provided for @setBudget3.
  ///
  /// In en, this message translates to:
  /// **'Set budget'**
  String get setBudget3;

  /// No description provided for @removeBudget.
  ///
  /// In en, this message translates to:
  /// **'Remove budget'**
  String get removeBudget;

  /// No description provided for @changeGroup.
  ///
  /// In en, this message translates to:
  /// **'Change group'**
  String get changeGroup;

  /// No description provided for @removeFromGroup.
  ///
  /// In en, this message translates to:
  /// **'Remove from group'**
  String get removeFromGroup;

  /// No description provided for @acrossAllYourAccounts.
  ///
  /// In en, this message translates to:
  /// **'Across all your accounts'**
  String get acrossAllYourAccounts;

  /// No description provided for @noCap.
  ///
  /// In en, this message translates to:
  /// **'No cap'**
  String get noCap;

  /// No description provided for @setAMonthlyLimitTo.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly limit to track what\'s left'**
  String get setAMonthlyLimitTo;

  /// No description provided for @someForeignCurrencyTransactionsAre.
  ///
  /// In en, this message translates to:
  /// **'Some foreign-currency transactions are excluded because an exchange rate is unavailable. The spending total may be incomplete.'**
  String get someForeignCurrencyTransactionsAre;

  /// No description provided for @otherSpending.
  ///
  /// In en, this message translates to:
  /// **'Other spending'**
  String get otherSpending;

  /// No description provided for @uncategorizedHiddenCategoriesTransferFees.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized, hidden categories & transfer fees'**
  String get uncategorizedHiddenCategoriesTransferFees;

  /// No description provided for @allCategoriesHaveABudget.
  ///
  /// In en, this message translates to:
  /// **'All categories have a budget set for this period'**
  String get allCategoriesHaveABudget;

  /// No description provided for @addCategory3.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get addCategory3;

  /// No description provided for @custom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @howMuchDoYouWant.
  ///
  /// In en, this message translates to:
  /// **'How much do you want to allow this group this period?'**
  String get howMuchDoYouWant;

  /// No description provided for @groupBudget.
  ///
  /// In en, this message translates to:
  /// **'Group Budget'**
  String get groupBudget;

  /// No description provided for @independentGroupLimit.
  ///
  /// In en, this message translates to:
  /// **'Independent group limit'**
  String get independentGroupLimit;

  /// No description provided for @independentCapForTheGroup.
  ///
  /// In en, this message translates to:
  /// **'Independent cap for the group; never double-counts child category limits.'**
  String get independentCapForTheGroup;

  /// No description provided for @saveGroupBudget.
  ///
  /// In en, this message translates to:
  /// **'Save group budget'**
  String get saveGroupBudget;

  /// No description provided for @removeGroupLimit.
  ///
  /// In en, this message translates to:
  /// **'Remove group limit'**
  String get removeGroupLimit;

  /// No description provided for @mmm.
  ///
  /// In en, this message translates to:
  /// **'MMM'**
  String get mmm;

  /// No description provided for @couldNotRefreshBudget.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh budget'**
  String get couldNotRefreshBudget;

  /// No description provided for @noMatchingCategories.
  ///
  /// In en, this message translates to:
  /// **'No matching categories'**
  String get noMatchingCategories;

  /// No description provided for @allCategoriesAreOrganizedIn.
  ///
  /// In en, this message translates to:
  /// **'All categories are organized in groups'**
  String get allCategoriesAreOrganizedIn;

  /// No description provided for @defaultOrder.
  ///
  /// In en, this message translates to:
  /// **'Default order'**
  String get defaultOrder;

  /// No description provided for @mostUsed2.
  ///
  /// In en, this message translates to:
  /// **'Most used'**
  String get mostUsed2;

  /// No description provided for @leastUsed.
  ///
  /// In en, this message translates to:
  /// **'Least used'**
  String get leastUsed;

  /// No description provided for @aZ.
  ///
  /// In en, this message translates to:
  /// **'A → Z'**
  String get aZ;

  /// No description provided for @newCategory2.
  ///
  /// In en, this message translates to:
  /// **'New Category'**
  String get newCategory2;

  /// No description provided for @knowWhatLeavesEveryMonth.
  ///
  /// In en, this message translates to:
  /// **'Know what leaves every month'**
  String get knowWhatLeavesEveryMonth;

  /// No description provided for @addASubscription.
  ///
  /// In en, this message translates to:
  /// **'Add a subscription'**
  String get addASubscription;

  /// No description provided for @perYear2.
  ///
  /// In en, this message translates to:
  /// **'Per year'**
  String get perYear2;

  /// No description provided for @perMonth2.
  ///
  /// In en, this message translates to:
  /// **'Per month'**
  String get perMonth2;

  /// No description provided for @mo2.
  ///
  /// In en, this message translates to:
  /// **'Mo'**
  String get mo2;

  /// No description provided for @yr.
  ///
  /// In en, this message translates to:
  /// **'Yr'**
  String get yr;

  /// No description provided for @yourSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Your subscriptions'**
  String get yourSubscriptions;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @quarterly.
  ///
  /// In en, this message translates to:
  /// **'Quarterly'**
  String get quarterly;

  /// No description provided for @searchServices.
  ///
  /// In en, this message translates to:
  /// **'Search services...'**
  String get searchServices;

  /// No description provided for @customSubscription.
  ///
  /// In en, this message translates to:
  /// **'Custom Subscription'**
  String get customSubscription;

  /// No description provided for @addAnyServiceManually.
  ///
  /// In en, this message translates to:
  /// **'Add any service manually'**
  String get addAnyServiceManually;

  /// No description provided for @noMatchingServicesFound.
  ///
  /// In en, this message translates to:
  /// **'No matching services found'**
  String get noMatchingServicesFound;

  /// No description provided for @popular3.
  ///
  /// In en, this message translates to:
  /// **'POPULAR'**
  String get popular3;

  /// No description provided for @browseAllServices.
  ///
  /// In en, this message translates to:
  /// **'Browse all services'**
  String get browseAllServices;

  /// No description provided for @recurringSubscription.
  ///
  /// In en, this message translates to:
  /// **'Recurring subscription'**
  String get recurringSubscription;

  /// No description provided for @serviceName.
  ///
  /// In en, this message translates to:
  /// **'SERVICE NAME'**
  String get serviceName;

  /// No description provided for @eGGymInternetNetflix.
  ///
  /// In en, this message translates to:
  /// **'e.g., Gym, Internet, Netflix'**
  String get eGGymInternetNetflix;

  /// No description provided for @billingCycle.
  ///
  /// In en, this message translates to:
  /// **'BILLING CYCLE'**
  String get billingCycle;

  /// No description provided for @nextRenewal.
  ///
  /// In en, this message translates to:
  /// **'Next renewal'**
  String get nextRenewal;

  /// No description provided for @category3.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category3;

  /// No description provided for @category4.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category4;

  /// No description provided for @paymentAccount.
  ///
  /// In en, this message translates to:
  /// **'Payment account'**
  String get paymentAccount;

  /// No description provided for @recordingMode.
  ///
  /// In en, this message translates to:
  /// **'RECORDING MODE'**
  String get recordingMode;

  /// No description provided for @manualMe.
  ///
  /// In en, this message translates to:
  /// **'Manual (Me)'**
  String get manualMe;

  /// No description provided for @autoAdd.
  ///
  /// In en, this message translates to:
  /// **'Auto-add'**
  String get autoAdd;

  /// No description provided for @youConfirmEachRenewalManually.
  ///
  /// In en, this message translates to:
  /// **'You confirm each renewal manually; nothing is deducted automatically.'**
  String get youConfirmEachRenewalManually;

  /// No description provided for @automaticallyRecordedOnEachRenewal.
  ///
  /// In en, this message translates to:
  /// **'Automatically recorded on each renewal date.'**
  String get automaticallyRecordedOnEachRenewal;

  /// No description provided for @notesOptional2.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)...'**
  String get notesOptional2;

  /// No description provided for @addSubscription.
  ///
  /// In en, this message translates to:
  /// **'Add subscription'**
  String get addSubscription;

  /// No description provided for @noPayoutRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No payout recorded yet'**
  String get noPayoutRecordedYet;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @activeAutoAdd.
  ///
  /// In en, this message translates to:
  /// **'Active · Auto-add'**
  String get activeAutoAdd;

  /// No description provided for @activeManual.
  ///
  /// In en, this message translates to:
  /// **'Active · Manual'**
  String get activeManual;

  /// No description provided for @nextPayout.
  ///
  /// In en, this message translates to:
  /// **'Next payout'**
  String get nextPayout;

  /// No description provided for @paused2.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused2;

  /// No description provided for @lastPayout.
  ///
  /// In en, this message translates to:
  /// **'Last payout'**
  String get lastPayout;

  /// No description provided for @on.
  ///
  /// In en, this message translates to:
  /// **'ON'**
  String get on;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'OFF'**
  String get off;

  /// No description provided for @expectedIncomeIsInformationalMoney.
  ///
  /// In en, this message translates to:
  /// **'Expected income is informational — Money Flow updates only when a payout is recorded.'**
  String get expectedIncomeIsInformationalMoney;

  /// No description provided for @recordIncome3.
  ///
  /// In en, this message translates to:
  /// **'Record income'**
  String get recordIncome3;

  /// No description provided for @frequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get frequency;

  /// No description provided for @nextExpected.
  ///
  /// In en, this message translates to:
  /// **'Next expected'**
  String get nextExpected;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @recentPayouts.
  ///
  /// In en, this message translates to:
  /// **'Recent payouts'**
  String get recentPayouts;

  /// No description provided for @pauseSource.
  ///
  /// In en, this message translates to:
  /// **'Pause source'**
  String get pauseSource;

  /// No description provided for @resumeSource.
  ///
  /// In en, this message translates to:
  /// **'Resume source'**
  String get resumeSource;

  /// No description provided for @deleteSource.
  ///
  /// In en, this message translates to:
  /// **'Delete source'**
  String get deleteSource;

  /// No description provided for @paymentDate.
  ///
  /// In en, this message translates to:
  /// **'Payment date'**
  String get paymentDate;

  /// No description provided for @enterAmount0.
  ///
  /// In en, this message translates to:
  /// **'Enter amount > 0'**
  String get enterAmount0;

  /// No description provided for @enterAValidExchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid exchange rate'**
  String get enterAValidExchangeRate;

  /// No description provided for @record.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get record;

  /// No description provided for @deleteIncomeSource.
  ///
  /// In en, this message translates to:
  /// **'Delete income source'**
  String get deleteIncomeSource;

  /// No description provided for @alsoDeletePastRecordedTransactions.
  ///
  /// In en, this message translates to:
  /// **'Also delete past recorded transactions'**
  String get alsoDeletePastRecordedTransactions;

  /// No description provided for @weekly2.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly2;

  /// No description provided for @monthly2.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly2;

  /// No description provided for @yearly2.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get yearly2;

  /// No description provided for @recurringIncome.
  ///
  /// In en, this message translates to:
  /// **'Recurring income'**
  String get recurringIncome;

  /// No description provided for @expectedEachMonth.
  ///
  /// In en, this message translates to:
  /// **'Expected each month'**
  String get expectedEachMonth;

  /// No description provided for @activeSourcesTotalExpectationsDo.
  ///
  /// In en, this message translates to:
  /// **'Active sources total — expectations do not change balances until recorded'**
  String get activeSourcesTotalExpectationsDo;

  /// No description provided for @receivedThisCycle.
  ///
  /// In en, this message translates to:
  /// **'Received this cycle'**
  String get receivedThisCycle;

  /// No description provided for @spentThisCycle.
  ///
  /// In en, this message translates to:
  /// **'Spent this cycle'**
  String get spentThisCycle;

  /// No description provided for @overspentBy.
  ///
  /// In en, this message translates to:
  /// **'Overspent by'**
  String get overspentBy;

  /// No description provided for @leftOver2.
  ///
  /// In en, this message translates to:
  /// **'Left over'**
  String get leftOver2;

  /// No description provided for @sources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get sources;

  /// No description provided for @noIncomeSetUpYet.
  ///
  /// In en, this message translates to:
  /// **'No income set up yet'**
  String get noIncomeSetUpYet;

  /// No description provided for @addYourSalaryAndAnything.
  ///
  /// In en, this message translates to:
  /// **'Add your salary and anything else that arrives regularly.'**
  String get addYourSalaryAndAnything;

  /// No description provided for @addRecurringIncome.
  ///
  /// In en, this message translates to:
  /// **'Add recurring income'**
  String get addRecurringIncome;

  /// No description provided for @addBankCertificate.
  ///
  /// In en, this message translates to:
  /// **'Add bank certificate'**
  String get addBankCertificate;

  /// No description provided for @searchCategories3.
  ///
  /// In en, this message translates to:
  /// **'Search categories...'**
  String get searchCategories3;

  /// No description provided for @noMatchingCategoriesFound2.
  ///
  /// In en, this message translates to:
  /// **'No matching categories found'**
  String get noMatchingCategoriesFound2;

  /// No description provided for @noCategoriesAvailable3.
  ///
  /// In en, this message translates to:
  /// **'No categories available'**
  String get noCategoriesAvailable3;

  /// No description provided for @enterIncomeSourceName.
  ///
  /// In en, this message translates to:
  /// **'Enter income source name'**
  String get enterIncomeSourceName;

  /// No description provided for @enterAValidAmountGreater.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount greater than zero'**
  String get enterAValidAmountGreater;

  /// No description provided for @selectADepositAccount.
  ///
  /// In en, this message translates to:
  /// **'Select a deposit account'**
  String get selectADepositAccount;

  /// No description provided for @enterAValidCustomInterval.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid custom interval'**
  String get enterAValidCustomInterval;

  /// No description provided for @monthly3.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly3;

  /// No description provided for @lbl3m.
  ///
  /// In en, this message translates to:
  /// **'3M'**
  String get lbl3m;

  /// No description provided for @yearly3.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get yearly3;

  /// No description provided for @custom2.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom2;

  /// No description provided for @days.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get days;

  /// No description provided for @weeks.
  ///
  /// In en, this message translates to:
  /// **'Weeks'**
  String get weeks;

  /// No description provided for @months.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get months;

  /// No description provided for @years.
  ///
  /// In en, this message translates to:
  /// **'Years'**
  String get years;

  /// No description provided for @editIncomeSource.
  ///
  /// In en, this message translates to:
  /// **'Edit income source'**
  String get editIncomeSource;

  /// No description provided for @incomeSource.
  ///
  /// In en, this message translates to:
  /// **'Income source'**
  String get incomeSource;

  /// No description provided for @eGSalary.
  ///
  /// In en, this message translates to:
  /// **'e.g. Salary'**
  String get eGSalary;

  /// No description provided for @aClearNameForThis.
  ///
  /// In en, this message translates to:
  /// **'A clear name for this income source, e.g. Monthly Salary or Freelance'**
  String get aClearNameForThis;

  /// No description provided for @expectedAmount.
  ///
  /// In en, this message translates to:
  /// **'Expected amount'**
  String get expectedAmount;

  /// No description provided for @referenceEstimateOnlyItWill.
  ///
  /// In en, this message translates to:
  /// **'Reference estimate only; it will not affect your balance until recorded or auto-added'**
  String get referenceEstimateOnlyItWill;

  /// No description provided for @howOften.
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get howOften;

  /// No description provided for @every.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get every;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// No description provided for @nextExpected2.
  ///
  /// In en, this message translates to:
  /// **'Next expected'**
  String get nextExpected2;

  /// No description provided for @fetchingLiveExchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Fetching live exchange rate...'**
  String get fetchingLiveExchangeRate;

  /// No description provided for @couldNotFetchExchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Could not fetch exchange rate; enter it manually or tap refresh.'**
  String get couldNotFetchExchangeRate;

  /// No description provided for @whoAddsIt.
  ///
  /// In en, this message translates to:
  /// **'Who adds it'**
  String get whoAddsIt;

  /// No description provided for @me.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get me;

  /// No description provided for @yourBalanceStaysUnchangedUntil.
  ///
  /// In en, this message translates to:
  /// **'Your balance stays unchanged until you tap Record payment and confirm the amount & date.'**
  String get yourBalanceStaysUnchangedUntil;

  /// No description provided for @noteAutoAddAutomaticallyCreates.
  ///
  /// In en, this message translates to:
  /// **'Note: Auto-add automatically creates a real income transaction and credits your deposit account on the scheduled date without manual confirmation. You can pause it anytime without deleting past transactions.'**
  String get noteAutoAddAutomaticallyCreates;

  /// No description provided for @optionalExtraDetailsToHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional extra details to help you track this income source'**
  String get optionalExtraDetailsToHelp;

  /// No description provided for @saveSource.
  ///
  /// In en, this message translates to:
  /// **'Save source'**
  String get saveSource;

  /// No description provided for @whatYourSourcesAddUp.
  ///
  /// In en, this message translates to:
  /// **'What your sources add up to — not what has arrived yet'**
  String get whatYourSourcesAddUp;

  /// No description provided for @overspentBy2.
  ///
  /// In en, this message translates to:
  /// **'Overspent by'**
  String get overspentBy2;

  /// No description provided for @enterAValidStatementBillAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid statement bill amount.'**
  String get enterAValidStatementBillAmount;

  /// No description provided for @dueDateCannotBeEarlierThan.
  ///
  /// In en, this message translates to:
  /// **'Due date cannot be earlier than closing date.'**
  String get dueDateCannotBeEarlierThan;

  /// No description provided for @enterATitleForTheExisting.
  ///
  /// In en, this message translates to:
  /// **'Enter a title for the existing installment.'**
  String get enterATitleForTheExisting;

  /// No description provided for @installmentMonthsMustBeAtLeast.
  ///
  /// In en, this message translates to:
  /// **'Installment months must be at least 1.'**
  String get installmentMonthsMustBeAtLeast;

  /// No description provided for @creditCardOpening.
  ///
  /// In en, this message translates to:
  /// **'Credit card opening'**
  String get creditCardOpening;

  /// No description provided for @splitYourExistingCardBalance.
  ///
  /// In en, this message translates to:
  /// **'Split your existing card balance'**
  String get splitYourExistingCardBalance;

  /// No description provided for @saveContinue.
  ///
  /// In en, this message translates to:
  /// **'Save & continue'**
  String get saveContinue;

  /// No description provided for @saveSplit.
  ///
  /// In en, this message translates to:
  /// **'Save Split'**
  String get saveSplit;

  /// No description provided for @lastStatementBillOptional.
  ///
  /// In en, this message translates to:
  /// **'Last statement bill (optional)'**
  String get lastStatementBillOptional;

  /// No description provided for @wasThisBillAlreadyPaid.
  ///
  /// In en, this message translates to:
  /// **'Was this bill already paid?'**
  String get wasThisBillAlreadyPaid;

  /// No description provided for @yesPaid.
  ///
  /// In en, this message translates to:
  /// **'Yes, paid'**
  String get yesPaid;

  /// No description provided for @noUnpaid.
  ///
  /// In en, this message translates to:
  /// **'No, unpaid'**
  String get noUnpaid;

  /// No description provided for @closedOn.
  ///
  /// In en, this message translates to:
  /// **'Closed on'**
  String get closedOn;

  /// No description provided for @dueOn.
  ///
  /// In en, this message translates to:
  /// **'Due on'**
  String get dueOn;

  /// No description provided for @doYouHaveExistingInstallments.
  ///
  /// In en, this message translates to:
  /// **'Do you have existing installments?'**
  String get doYouHaveExistingInstallments;

  /// No description provided for @installmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Installment title'**
  String get installmentTitle;

  /// No description provided for @eGMacbookAirPhone.
  ///
  /// In en, this message translates to:
  /// **'e.g. MacBook Air, Phone...'**
  String get eGMacbookAirPhone;

  /// No description provided for @amount2.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount2;

  /// No description provided for @months2.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get months2;

  /// No description provided for @addInstallment.
  ///
  /// In en, this message translates to:
  /// **'Add installment'**
  String get addInstallment;

  /// No description provided for @selectAccount2.
  ///
  /// In en, this message translates to:
  /// **'Select account'**
  String get selectAccount2;

  /// No description provided for @cannotUpdateCreditCardWhileOffline.
  ///
  /// In en, this message translates to:
  /// **'Cannot update credit card while offline.'**
  String get cannotUpdateCreditCardWhileOffline;

  /// No description provided for @enterAValidCreditLimit.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid credit limit'**
  String get enterAValidCreditLimit;

  /// No description provided for @enterADayBetween1And.
  ///
  /// In en, this message translates to:
  /// **'Enter a day between 1 and 31'**
  String get enterADayBetween1And;

  /// No description provided for @invalidPercent.
  ///
  /// In en, this message translates to:
  /// **'Invalid percent'**
  String get invalidPercent;

  /// No description provided for @useAPercentAbove0And.
  ///
  /// In en, this message translates to:
  /// **'Use a percent above 0 and up to 100, like 5.'**
  String get useAPercentAbove0And;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @cash4.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash4;

  /// No description provided for @cannotDeleteTheDefaultAccount.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete the default account'**
  String get cannotDeleteTheDefaultAccount;

  /// No description provided for @deleteAccount2.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount2;

  /// No description provided for @paidInFull.
  ///
  /// In en, this message translates to:
  /// **'Paid in full'**
  String get paidInFull;

  /// No description provided for @partiallyPaid.
  ///
  /// In en, this message translates to:
  /// **'Partially paid'**
  String get partiallyPaid;

  /// No description provided for @overdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue;

  /// No description provided for @unpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get unpaid;

  /// No description provided for @addBillAmount.
  ///
  /// In en, this message translates to:
  /// **'Add bill amount'**
  String get addBillAmount;

  /// No description provided for @recordYourCycleStatementBillAnd.
  ///
  /// In en, this message translates to:
  /// **'Record your cycle statement bill and due date.'**
  String get recordYourCycleStatementBillAnd;

  /// No description provided for @enterAValidStatementAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid statement amount.'**
  String get enterAValidStatementAmount;

  /// No description provided for @closingDate.
  ///
  /// In en, this message translates to:
  /// **'Closing date'**
  String get closingDate;

  /// No description provided for @dueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get dueDate;

  /// No description provided for @eGDecemberCycleStatement.
  ///
  /// In en, this message translates to:
  /// **'e.g. December cycle statement'**
  String get eGDecemberCycleStatement;

  /// No description provided for @whichAccountDoYouUsuallyPay.
  ///
  /// In en, this message translates to:
  /// **'Which account do you usually pay from?'**
  String get whichAccountDoYouUsuallyPay;

  /// No description provided for @noBalanceOwedToPay.
  ///
  /// In en, this message translates to:
  /// **'No balance owed to pay.'**
  String get noBalanceOwedToPay;

  /// No description provided for @addACashBankOrE.
  ///
  /// In en, this message translates to:
  /// **'Add a cash, bank, or e-wallet account first.'**
  String get addACashBankOrE;

  /// No description provided for @payCard.
  ///
  /// In en, this message translates to:
  /// **'Pay card'**
  String get payCard;

  /// No description provided for @confirmPayment.
  ///
  /// In en, this message translates to:
  /// **'Confirm Payment'**
  String get confirmPayment;

  /// No description provided for @enterAPaymentAmountGreaterThan.
  ///
  /// In en, this message translates to:
  /// **'Enter a payment amount greater than zero.'**
  String get enterAPaymentAmountGreaterThan;

  /// No description provided for @selectedWalletMustBeSyncedFirst.
  ///
  /// In en, this message translates to:
  /// **'Selected wallet must be synced first.'**
  String get selectedWalletMustBeSyncedFirst;

  /// No description provided for @yourSavedDefaultPaymentAccountWas.
  ///
  /// In en, this message translates to:
  /// **'Your saved default payment account was deleted or is no longer valid. Please choose another account.'**
  String get yourSavedDefaultPaymentAccountWas;

  /// No description provided for @payingToward.
  ///
  /// In en, this message translates to:
  /// **'Paying toward'**
  String get payingToward;

  /// No description provided for @statementBillGeneralBalance.
  ///
  /// In en, this message translates to:
  /// **'Statement bill / General balance'**
  String get statementBillGeneralBalance;

  /// No description provided for @generalBalance.
  ///
  /// In en, this message translates to:
  /// **'General balance'**
  String get generalBalance;

  /// No description provided for @close2.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close2;

  /// No description provided for @editInstallment.
  ///
  /// In en, this message translates to:
  /// **'Edit installment'**
  String get editInstallment;

  /// No description provided for @splitAPurchaseIntoMonthlyPayments.
  ///
  /// In en, this message translates to:
  /// **'Split a purchase into monthly payments and track due dates.'**
  String get splitAPurchaseIntoMonthlyPayments;

  /// No description provided for @enterValidInstallmentDetails.
  ///
  /// In en, this message translates to:
  /// **'Enter valid installment details.'**
  String get enterValidInstallmentDetails;

  /// No description provided for @alreadyInBalance.
  ///
  /// In en, this message translates to:
  /// **'Already in balance'**
  String get alreadyInBalance;

  /// No description provided for @newPurchase.
  ///
  /// In en, this message translates to:
  /// **'New purchase'**
  String get newPurchase;

  /// No description provided for @noNewExpenseAddedSplitsPart.
  ///
  /// In en, this message translates to:
  /// **'No new expense added — splits part of your current card balance.'**
  String get noNewExpenseAddedSplitsPart;

  /// No description provided for @addsThePurchaseToYourCard.
  ///
  /// In en, this message translates to:
  /// **'Adds the purchase to your card debt and records a new expense.'**
  String get addsThePurchaseToYourCard;

  /// No description provided for @title3.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title3;

  /// No description provided for @eGIphone16ProLaptop.
  ///
  /// In en, this message translates to:
  /// **'e.g. iPhone 16 Pro, Laptop...'**
  String get eGIphone16ProLaptop;

  /// No description provided for @totalAmount2.
  ///
  /// In en, this message translates to:
  /// **'Total amount'**
  String get totalAmount2;

  /// No description provided for @months3.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get months3;

  /// No description provided for @interest.
  ///
  /// In en, this message translates to:
  /// **'Interest'**
  String get interest;

  /// No description provided for @totalInterestOverPlan.
  ///
  /// In en, this message translates to:
  /// **'Total interest over plan'**
  String get totalInterestOverPlan;

  /// No description provided for @firstInstallmentDate.
  ///
  /// In en, this message translates to:
  /// **'First installment date'**
  String get firstInstallmentDate;

  /// No description provided for @syncYourRealCardLimitAnd.
  ///
  /// In en, this message translates to:
  /// **'Sync your real card limit and record any difference.'**
  String get syncYourRealCardLimitAnd;

  /// No description provided for @updateRecord.
  ///
  /// In en, this message translates to:
  /// **'Update & Record'**
  String get updateRecord;

  /// No description provided for @availableCreditMustBeBetween0.
  ///
  /// In en, this message translates to:
  /// **'Available credit must be between 0 and credit limit.'**
  String get availableCreditMustBeBetween0;

  /// No description provided for @reasonOptional.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get reasonOptional;

  /// No description provided for @eGBankFeeCashbackAdjustment.
  ///
  /// In en, this message translates to:
  /// **'e.g. Bank fee, cashback, adjustment'**
  String get eGBankFeeCashbackAdjustment;

  /// No description provided for @overdue2.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue2;

  /// No description provided for @en.
  ///
  /// In en, this message translates to:
  /// **'en'**
  String get en;

  /// No description provided for @limit.
  ///
  /// In en, this message translates to:
  /// **'Limit'**
  String get limit;

  /// No description provided for @available2.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get available2;

  /// No description provided for @used.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get used;

  /// No description provided for @statement.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get statement;

  /// No description provided for @dueIn.
  ///
  /// In en, this message translates to:
  /// **'Due in'**
  String get dueIn;

  /// No description provided for @confirmLegacyCardBalance.
  ///
  /// In en, this message translates to:
  /// **'Confirm legacy card balance'**
  String get confirmLegacyCardBalance;

  /// No description provided for @confirmYourCurrentAvailableCreditBefore.
  ///
  /// In en, this message translates to:
  /// **'Confirm your current available credit before relying on statement details.'**
  String get confirmYourCurrentAvailableCreditBefore;

  /// No description provided for @updateAvailableCredit.
  ///
  /// In en, this message translates to:
  /// **'Update available credit'**
  String get updateAvailableCredit;

  /// No description provided for @confirmCurrent.
  ///
  /// In en, this message translates to:
  /// **'Confirm current'**
  String get confirmCurrent;

  /// No description provided for @statementCycle.
  ///
  /// In en, this message translates to:
  /// **'Statement & Cycle'**
  String get statementCycle;

  /// No description provided for @statementBill.
  ///
  /// In en, this message translates to:
  /// **'Statement bill'**
  String get statementBill;

  /// No description provided for @noBillAdded.
  ///
  /// In en, this message translates to:
  /// **'No bill added'**
  String get noBillAdded;

  /// No description provided for @nextPaymentDue.
  ///
  /// In en, this message translates to:
  /// **'Next payment due'**
  String get nextPaymentDue;

  /// No description provided for @none2.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none2;

  /// No description provided for @purchasesCurrentCycle.
  ///
  /// In en, this message translates to:
  /// **'Purchases (current cycle)'**
  String get purchasesCurrentCycle;

  /// No description provided for @futureInstallments.
  ///
  /// In en, this message translates to:
  /// **'Future installments'**
  String get futureInstallments;

  /// No description provided for @dueNow.
  ///
  /// In en, this message translates to:
  /// **'Due now'**
  String get dueNow;

  /// No description provided for @savedAccountDeletedOrInvalidChoose.
  ///
  /// In en, this message translates to:
  /// **'Saved account deleted or invalid — choose another'**
  String get savedAccountDeletedOrInvalidChoose;

  /// No description provided for @notSet2.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet2;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @installmentPlans.
  ///
  /// In en, this message translates to:
  /// **'Installment plans'**
  String get installmentPlans;

  /// No description provided for @noInstallmentPlans.
  ///
  /// In en, this message translates to:
  /// **'No installment plans.'**
  String get noInstallmentPlans;

  /// No description provided for @deleteInstallment.
  ///
  /// In en, this message translates to:
  /// **'Delete Installment'**
  String get deleteInstallment;

  /// No description provided for @manage2.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage2;

  /// No description provided for @setCurrentStatementBillAmount.
  ///
  /// In en, this message translates to:
  /// **'Set current statement bill amount'**
  String get setCurrentStatementBillAmount;

  /// No description provided for @adjustAvailableCreditManually.
  ///
  /// In en, this message translates to:
  /// **'Adjust available credit manually'**
  String get adjustAvailableCreditManually;

  /// No description provided for @splitExistingBalance.
  ///
  /// In en, this message translates to:
  /// **'Split existing balance'**
  String get splitExistingBalance;

  /// No description provided for @splitBalanceBetweenBillInstallments.
  ///
  /// In en, this message translates to:
  /// **'Split balance between bill & installments'**
  String get splitBalanceBetweenBillInstallments;

  /// No description provided for @creditCard.
  ///
  /// In en, this message translates to:
  /// **'Credit Card'**
  String get creditCard;

  /// No description provided for @cardNumbers2.
  ///
  /// In en, this message translates to:
  /// **'Card numbers'**
  String get cardNumbers2;

  /// No description provided for @smsPhrases2.
  ///
  /// In en, this message translates to:
  /// **'SMS phrases'**
  String get smsPhrases2;

  /// No description provided for @countedInTotals2.
  ///
  /// In en, this message translates to:
  /// **'Counted in totals'**
  String get countedInTotals2;

  /// No description provided for @incompleteValuation.
  ///
  /// In en, this message translates to:
  /// **'-- · Incomplete valuation'**
  String get incompleteValuation;

  /// No description provided for @portfolioPerformanceAppearsAfterTwoReal.
  ///
  /// In en, this message translates to:
  /// **'Portfolio performance appears after two real valuations are available.'**
  String get portfolioPerformanceAppearsAfterTwoReal;

  /// No description provided for @topUp6.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp6;

  /// No description provided for @archivedPortfolioReadOnlyIncludedIn.
  ///
  /// In en, this message translates to:
  /// **'Archived portfolio (read-only — included in Net Worth)'**
  String get archivedPortfolioReadOnlyIncludedIn;

  /// No description provided for @closedPortfolioReadOnlyHistoryLocked.
  ///
  /// In en, this message translates to:
  /// **'Closed portfolio (read-only — history locked)'**
  String get closedPortfolioReadOnlyHistoryLocked;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @cash5.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash5;

  /// No description provided for @putIn.
  ///
  /// In en, this message translates to:
  /// **'Put in'**
  String get putIn;

  /// No description provided for @tookOut.
  ///
  /// In en, this message translates to:
  /// **'Took out'**
  String get tookOut;

  /// No description provided for @realizedPL.
  ///
  /// In en, this message translates to:
  /// **'Realized P&L'**
  String get realizedPL;

  /// No description provided for @worthNow.
  ///
  /// In en, this message translates to:
  /// **'Worth now'**
  String get worthNow;

  /// No description provided for @simpleReturn.
  ///
  /// In en, this message translates to:
  /// **'Simple return'**
  String get simpleReturn;

  /// No description provided for @noActiveHoldingsYetTapBuy.
  ///
  /// In en, this message translates to:
  /// **'No active holdings yet. Tap \"Buy\" to start.'**
  String get noActiveHoldingsYetTapBuy;

  /// No description provided for @manage3.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage3;

  /// No description provided for @buy2.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get buy2;

  /// No description provided for @addAStockOrCoinTo.
  ///
  /// In en, this message translates to:
  /// **'Add a stock or coin to this portfolio'**
  String get addAStockOrCoinTo;

  /// No description provided for @moveMoneyInFromAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Move money in from another account'**
  String get moveMoneyInFromAnotherAccount;

  /// No description provided for @withdraw5.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw5;

  /// No description provided for @moveMoneyBackToAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Move money back to another account'**
  String get moveMoneyBackToAnotherAccount;

  /// No description provided for @noCashAvailableInPortfolioTo.
  ///
  /// In en, this message translates to:
  /// **'No cash available in portfolio to withdraw.'**
  String get noCashAvailableInPortfolioTo;

  /// No description provided for @archiveOrClose.
  ///
  /// In en, this message translates to:
  /// **'Archive or close'**
  String get archiveOrClose;

  /// No description provided for @hideOrPermanentlyClosePortfolio.
  ///
  /// In en, this message translates to:
  /// **'Hide or permanently close portfolio'**
  String get hideOrPermanentlyClosePortfolio;

  /// No description provided for @details2.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details2;

  /// No description provided for @portfolioName.
  ///
  /// In en, this message translates to:
  /// **'Portfolio name'**
  String get portfolioName;

  /// No description provided for @brokerPlatform.
  ///
  /// In en, this message translates to:
  /// **'Broker / Platform'**
  String get brokerPlatform;

  /// No description provided for @currency3.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency3;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @live.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get live;

  /// No description provided for @delayed.
  ///
  /// In en, this message translates to:
  /// **'Delayed'**
  String get delayed;

  /// No description provided for @lastClose.
  ///
  /// In en, this message translates to:
  /// **'Last close'**
  String get lastClose;

  /// No description provided for @cached2.
  ///
  /// In en, this message translates to:
  /// **'Cached'**
  String get cached2;

  /// No description provided for @manual2.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manual2;

  /// No description provided for @timeUnavailable.
  ///
  /// In en, this message translates to:
  /// **' · Time unavailable'**
  String get timeUnavailable;

  /// No description provided for @incompleteValuation2.
  ///
  /// In en, this message translates to:
  /// **'incomplete valuation'**
  String get incompleteValuation2;

  /// No description provided for @missingHistoricalFx.
  ///
  /// In en, this message translates to:
  /// **'missing historical FX'**
  String get missingHistoricalFx;

  /// No description provided for @unknownCostHistoricalFx.
  ///
  /// In en, this message translates to:
  /// **'unknown cost & historical FX'**
  String get unknownCostHistoricalFx;

  /// No description provided for @unknownCostBasis.
  ///
  /// In en, this message translates to:
  /// **'unknown cost basis'**
  String get unknownCostBasis;

  /// No description provided for @quantityUnknown.
  ///
  /// In en, this message translates to:
  /// **'Quantity unknown'**
  String get quantityUnknown;

  /// No description provided for @shares.
  ///
  /// In en, this message translates to:
  /// **'shares'**
  String get shares;

  /// No description provided for @setQuantityBeforeSelling.
  ///
  /// In en, this message translates to:
  /// **'Set quantity before selling'**
  String get setQuantityBeforeSelling;

  /// No description provided for @confirmQuantity.
  ///
  /// In en, this message translates to:
  /// **'Confirm quantity'**
  String get confirmQuantity;

  /// No description provided for @priceUnavailable2.
  ///
  /// In en, this message translates to:
  /// **'-- · Price unavailable'**
  String get priceUnavailable2;

  /// No description provided for @returnUnavailableBuyCostNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'Return unavailable (buy cost not recorded)'**
  String get returnUnavailableBuyCostNotRecorded;

  /// No description provided for @buyMore.
  ///
  /// In en, this message translates to:
  /// **'Buy more'**
  String get buyMore;

  /// No description provided for @holding.
  ///
  /// In en, this message translates to:
  /// **'Holding'**
  String get holding;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @averageCost.
  ///
  /// In en, this message translates to:
  /// **'Average cost'**
  String get averageCost;

  /// No description provided for @notRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not recorded'**
  String get notRecorded;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @selfReportedChange.
  ///
  /// In en, this message translates to:
  /// **'Self-reported change'**
  String get selfReportedChange;

  /// No description provided for @quantityIsUnknownConfirmHeldQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity is unknown. Confirm held quantity before selling.'**
  String get quantityIsUnknownConfirmHeldQuantity;

  /// No description provided for @legacyQuantity1NeedsConfirmationBefore.
  ///
  /// In en, this message translates to:
  /// **'Legacy quantity (1) needs confirmation before selling.'**
  String get legacyQuantity1NeedsConfirmationBefore;

  /// No description provided for @confirm2.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm2;

  /// No description provided for @manage4.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage4;

  /// No description provided for @addMoreUnitsToThisHolding.
  ///
  /// In en, this message translates to:
  /// **'Add more units to this holding'**
  String get addMoreUnitsToThisHolding;

  /// No description provided for @sellSomeOrAllUnitsOf.
  ///
  /// In en, this message translates to:
  /// **'Sell some or all units of this holding'**
  String get sellSomeOrAllUnitsOf;

  /// No description provided for @updatePrice.
  ///
  /// In en, this message translates to:
  /// **'Update price'**
  String get updatePrice;

  /// No description provided for @setCurrentUnitPriceManually.
  ///
  /// In en, this message translates to:
  /// **'Set current unit price manually'**
  String get setCurrentUnitPriceManually;

  /// No description provided for @priceHistory.
  ///
  /// In en, this message translates to:
  /// **'Price history'**
  String get priceHistory;

  /// No description provided for @viewRecordedPriceValuations.
  ///
  /// In en, this message translates to:
  /// **'View recorded price valuations'**
  String get viewRecordedPriceValuations;

  /// No description provided for @noHistoryYet.
  ///
  /// In en, this message translates to:
  /// **'No history yet.'**
  String get noHistoryYet;

  /// No description provided for @recordedPrices.
  ///
  /// In en, this message translates to:
  /// **'Recorded prices'**
  String get recordedPrices;

  /// No description provided for @unitPriceHistory.
  ///
  /// In en, this message translates to:
  /// **'Unit price history'**
  String get unitPriceHistory;

  /// No description provided for @couldNotLoadPriceHistory.
  ///
  /// In en, this message translates to:
  /// **'Could not load price history'**
  String get couldNotLoadPriceHistory;

  /// No description provided for @noHistoricalPricesForThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'No historical prices for this period'**
  String get noHistoricalPricesForThisPeriod;

  /// No description provided for @onePriceAvailableASecondPrice.
  ///
  /// In en, this message translates to:
  /// **'One price available; a second price is needed to show a trend'**
  String get onePriceAvailableASecondPrice;

  /// No description provided for @tradesValuationsAndLatestPriceThe.
  ///
  /// In en, this message translates to:
  /// **'Trades, valuations and latest price; the dashed line is not daily market history'**
  String get tradesValuationsAndLatestPriceThe;

  /// No description provided for @historicalMarketPrices.
  ///
  /// In en, this message translates to:
  /// **'Historical market prices'**
  String get historicalMarketPrices;

  /// No description provided for @createACashBankOrE.
  ///
  /// In en, this message translates to:
  /// **'Create a Cash, Bank, or E-Wallet account first.'**
  String get createACashBankOrE;

  /// No description provided for @cashToppedUpSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Cash topped up successfully'**
  String get cashToppedUpSuccessfully;

  /// No description provided for @cashWithdrawnSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Cash withdrawn successfully'**
  String get cashWithdrawnSuccessfully;

  /// No description provided for @selectAccount3.
  ///
  /// In en, this message translates to:
  /// **'Select Account'**
  String get selectAccount3;

  /// No description provided for @accountToReceiveSaleProceeds.
  ///
  /// In en, this message translates to:
  /// **'Account to receive sale proceeds'**
  String get accountToReceiveSaleProceeds;

  /// No description provided for @sellPosition.
  ///
  /// In en, this message translates to:
  /// **'Sell Position'**
  String get sellPosition;

  /// No description provided for @selectPosition.
  ///
  /// In en, this message translates to:
  /// **'Select Position'**
  String get selectPosition;

  /// No description provided for @availableToSell.
  ///
  /// In en, this message translates to:
  /// **'Available to sell'**
  String get availableToSell;

  /// No description provided for @units.
  ///
  /// In en, this message translates to:
  /// **'units'**
  String get units;

  /// No description provided for @sellQuantity.
  ///
  /// In en, this message translates to:
  /// **'Sell Quantity'**
  String get sellQuantity;

  /// No description provided for @sellUnitPrice.
  ///
  /// In en, this message translates to:
  /// **'Sell Unit Price'**
  String get sellUnitPrice;

  /// No description provided for @fees.
  ///
  /// In en, this message translates to:
  /// **'Fees'**
  String get fees;

  /// No description provided for @optional2.
  ///
  /// In en, this message translates to:
  /// **'(optional)'**
  String get optional2;

  /// No description provided for @depositProceedsTo2.
  ///
  /// In en, this message translates to:
  /// **'Deposit Proceeds To'**
  String get depositProceedsTo2;

  /// No description provided for @portfolioCash.
  ///
  /// In en, this message translates to:
  /// **'Portfolio Cash'**
  String get portfolioCash;

  /// No description provided for @liquidAccount.
  ///
  /// In en, this message translates to:
  /// **'Liquid Account'**
  String get liquidAccount;

  /// No description provided for @saleDate.
  ///
  /// In en, this message translates to:
  /// **'Sale Date'**
  String get saleDate;

  /// No description provided for @updatePrice2.
  ///
  /// In en, this message translates to:
  /// **'Update Price'**
  String get updatePrice2;

  /// No description provided for @currentRecordedPrice.
  ///
  /// In en, this message translates to:
  /// **'Current Recorded Price'**
  String get currentRecordedPrice;

  /// No description provided for @market.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get market;

  /// No description provided for @newUnitPrice.
  ///
  /// In en, this message translates to:
  /// **'New Unit Price'**
  String get newUnitPrice;

  /// No description provided for @newPositionValue.
  ///
  /// In en, this message translates to:
  /// **'New Position Value'**
  String get newPositionValue;

  /// No description provided for @savePrice.
  ///
  /// In en, this message translates to:
  /// **'Save Price'**
  String get savePrice;

  /// No description provided for @priceHistory2.
  ///
  /// In en, this message translates to:
  /// **'Price History'**
  String get priceHistory2;

  /// No description provided for @noVerifiedMarketHistoryOrRecorded.
  ///
  /// In en, this message translates to:
  /// **'No verified market history or recorded valuations yet.'**
  String get noVerifiedMarketHistoryOrRecorded;

  /// No description provided for @latestRecordedPrice.
  ///
  /// In en, this message translates to:
  /// **'Latest Recorded Price'**
  String get latestRecordedPrice;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get current;

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// No description provided for @unitPrice.
  ///
  /// In en, this message translates to:
  /// **'Unit Price'**
  String get unitPrice;

  /// No description provided for @saveChanges2.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges2;

  /// No description provided for @deleteTransaction2.
  ///
  /// In en, this message translates to:
  /// **'Delete Transaction'**
  String get deleteTransaction2;

  /// No description provided for @thisWillReverseTheCashAnd.
  ///
  /// In en, this message translates to:
  /// **'This will reverse the cash and position impact on both sides.'**
  String get thisWillReverseTheCashAnd;

  /// No description provided for @confirmHeldQuantity.
  ///
  /// In en, this message translates to:
  /// **'Confirm held quantity'**
  String get confirmHeldQuantity;

  /// No description provided for @archivePortfolio.
  ///
  /// In en, this message translates to:
  /// **'Archive portfolio'**
  String get archivePortfolio;

  /// No description provided for @closePortfolio.
  ///
  /// In en, this message translates to:
  /// **'Close portfolio'**
  String get closePortfolio;

  /// No description provided for @writeOffPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Write off portfolio'**
  String get writeOffPortfolio;

  /// No description provided for @confirmWriteOff.
  ///
  /// In en, this message translates to:
  /// **'Confirm Write-Off'**
  String get confirmWriteOff;

  /// No description provided for @thisWritesOffThePortfolioFrom.
  ///
  /// In en, this message translates to:
  /// **'This writes off the portfolio from Net Worth and locks history without altering bank balances. Continue?'**
  String get thisWritesOffThePortfolioFrom;

  /// No description provided for @writeOff.
  ///
  /// In en, this message translates to:
  /// **'Write Off'**
  String get writeOff;

  /// No description provided for @gapsIndicateMissingHistoricalPriceFx.
  ///
  /// In en, this message translates to:
  /// **'Gaps indicate missing historical price/FX'**
  String get gapsIndicateMissingHistoricalPriceFx;

  /// No description provided for @paidFrom2.
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get paidFrom2;

  /// No description provided for @chooseWhereThePurchaseWasPaid.
  ///
  /// In en, this message translates to:
  /// **'Choose where the purchase was paid from'**
  String get chooseWhereThePurchaseWasPaid;

  /// No description provided for @noMoneyWillBeDeductedFrom.
  ///
  /// In en, this message translates to:
  /// **'No money will be deducted from an account'**
  String get noMoneyWillBeDeductedFrom;

  /// No description provided for @selectABrokerAndEnterA.
  ///
  /// In en, this message translates to:
  /// **'Select a broker and enter a portfolio name.'**
  String get selectABrokerAndEnterA;

  /// No description provided for @enterAValidValue.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid value.'**
  String get enterAValidValue;

  /// No description provided for @enterAValidQuantity.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid quantity.'**
  String get enterAValidQuantity;

  /// No description provided for @enterActualBuyPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter actual buy price.'**
  String get enterActualBuyPrice;

  /// No description provided for @selectUpOrDown.
  ///
  /// In en, this message translates to:
  /// **'Select Up or Down.'**
  String get selectUpOrDown;

  /// No description provided for @heldAt.
  ///
  /// In en, this message translates to:
  /// **'Held at'**
  String get heldAt;

  /// No description provided for @whatIsIt.
  ///
  /// In en, this message translates to:
  /// **'What is it?'**
  String get whatIsIt;

  /// No description provided for @aStockAnEtfOrA.
  ///
  /// In en, this message translates to:
  /// **'A stock, an ETF or a coin.'**
  String get aStockAnEtfOrA;

  /// No description provided for @searchByNameOrSymbol.
  ///
  /// In en, this message translates to:
  /// **'Search by name or symbol'**
  String get searchByNameOrSymbol;

  /// No description provided for @searchByNameOrSymbol2.
  ///
  /// In en, this message translates to:
  /// **'Search by name or symbol'**
  String get searchByNameOrSymbol2;

  /// No description provided for @results.
  ///
  /// In en, this message translates to:
  /// **'RESULTS'**
  String get results;

  /// No description provided for @popular4.
  ///
  /// In en, this message translates to:
  /// **'POPULAR'**
  String get popular4;

  /// No description provided for @lastClose2.
  ///
  /// In en, this message translates to:
  /// **'last close'**
  String get lastClose2;

  /// No description provided for @whatItSWorth.
  ///
  /// In en, this message translates to:
  /// **'What it\'s worth'**
  String get whatItSWorth;

  /// No description provided for @amountBuyPrice.
  ///
  /// In en, this message translates to:
  /// **'Amount & buy price'**
  String get amountBuyPrice;

  /// No description provided for @sharesBuyPrice.
  ///
  /// In en, this message translates to:
  /// **'Shares & buy price'**
  String get sharesBuyPrice;

  /// No description provided for @whatIsItWorthNow2.
  ///
  /// In en, this message translates to:
  /// **'What is it worth now?'**
  String get whatIsItWorthNow2;

  /// No description provided for @theValueYourAppShowsFor.
  ///
  /// In en, this message translates to:
  /// **'The value your app shows for it today.'**
  String get theValueYourAppShowsFor;

  /// No description provided for @upOrDownOptional.
  ///
  /// In en, this message translates to:
  /// **'Up or down? (optional)'**
  String get upOrDownOptional;

  /// No description provided for @up2.
  ///
  /// In en, this message translates to:
  /// **'▲ Up'**
  String get up2;

  /// No description provided for @down2.
  ///
  /// In en, this message translates to:
  /// **'▼ Down'**
  String get down2;

  /// No description provided for @theNumberUnderItInYour.
  ///
  /// In en, this message translates to:
  /// **'The number under it in your app. Leave it empty if you just bought it.'**
  String get theNumberUnderItInYour;

  /// No description provided for @howMany.
  ///
  /// In en, this message translates to:
  /// **'How many?'**
  String get howMany;

  /// No description provided for @averageBuyPricePerShare.
  ///
  /// In en, this message translates to:
  /// **'Average buy price per share'**
  String get averageBuyPricePerShare;

  /// No description provided for @backdatedEnterActualPricePaidOn.
  ///
  /// In en, this message translates to:
  /// **'Backdated: enter actual price paid on that date'**
  String get backdatedEnterActualPricePaidOn;

  /// No description provided for @brokerageOrPlatformCommissionLeaveAt.
  ///
  /// In en, this message translates to:
  /// **'Brokerage or platform commission. Leave at 0 if none.'**
  String get brokerageOrPlatformCommissionLeaveAt;

  /// No description provided for @lblWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get lblWhen;

  /// No description provided for @whenYouBoughtThem.
  ///
  /// In en, this message translates to:
  /// **'When you bought them'**
  String get whenYouBoughtThem;

  /// No description provided for @heldAt2.
  ///
  /// In en, this message translates to:
  /// **'Held at'**
  String get heldAt2;

  /// No description provided for @chooseWhereYouHoldIt.
  ///
  /// In en, this message translates to:
  /// **'Choose where you hold it'**
  String get chooseWhereYouHoldIt;

  /// No description provided for @alreadyOwned.
  ///
  /// In en, this message translates to:
  /// **'Already owned'**
  String get alreadyOwned;

  /// No description provided for @thePurchaseCostWillBeDeducted.
  ///
  /// In en, this message translates to:
  /// **'The purchase cost will be deducted from portfolio cash.'**
  String get thePurchaseCostWillBeDeducted;

  /// No description provided for @thePurchaseCostWillBeDeducted2.
  ///
  /// In en, this message translates to:
  /// **'The purchase cost will be deducted from this account.'**
  String get thePurchaseCostWillBeDeducted2;

  /// No description provided for @noMoneyWillBeDeductedFrom2.
  ///
  /// In en, this message translates to:
  /// **'No money will be deducted from an account.'**
  String get noMoneyWillBeDeductedFrom2;

  /// No description provided for @addHolding.
  ///
  /// In en, this message translates to:
  /// **'Add holding'**
  String get addHolding;

  /// No description provided for @whichPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Which portfolio?'**
  String get whichPortfolio;

  /// No description provided for @theAppOrBrokerWhereYou.
  ///
  /// In en, this message translates to:
  /// **'The app or broker where you hold it.'**
  String get theAppOrBrokerWhereYou;

  /// No description provided for @newPortfolioBroker.
  ///
  /// In en, this message translates to:
  /// **'New portfolio / broker'**
  String get newPortfolioBroker;

  /// No description provided for @whereDoYouHoldIt.
  ///
  /// In en, this message translates to:
  /// **'Where do you hold it?'**
  String get whereDoYouHoldIt;

  /// No description provided for @yourBrokerOrAppEachOne.
  ///
  /// In en, this message translates to:
  /// **'Your broker or app. Each one is its own portfolio, with its own cash.'**
  String get yourBrokerOrAppEachOne;

  /// No description provided for @egypt.
  ///
  /// In en, this message translates to:
  /// **'EGYPT'**
  String get egypt;

  /// No description provided for @usGlobal.
  ///
  /// In en, this message translates to:
  /// **'US & GLOBAL'**
  String get usGlobal;

  /// No description provided for @crypto2.
  ///
  /// In en, this message translates to:
  /// **'CRYPTO'**
  String get crypto2;

  /// No description provided for @countedIn.
  ///
  /// In en, this message translates to:
  /// **'Counted in'**
  String get countedIn;

  /// No description provided for @itsCashAndTotalAreShown.
  ///
  /// In en, this message translates to:
  /// **'Its cash and total are shown in this currency. Stocks in another currency are converted.'**
  String get itsCashAndTotalAreShown;

  /// No description provided for @createPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Create Portfolio'**
  String get createPortfolio;

  /// No description provided for @semiAnnual.
  ///
  /// In en, this message translates to:
  /// **'Semi-annual'**
  String get semiAnnual;

  /// No description provided for @annual.
  ///
  /// In en, this message translates to:
  /// **'Annual'**
  String get annual;

  /// No description provided for @addACashBankOrE2.
  ///
  /// In en, this message translates to:
  /// **'Add a cash, bank, or e-wallet account first.'**
  String get addACashBankOrE2;

  /// No description provided for @recordIncome4.
  ///
  /// In en, this message translates to:
  /// **'Record income'**
  String get recordIncome4;

  /// No description provided for @recordIncome5.
  ///
  /// In en, this message translates to:
  /// **'Record income'**
  String get recordIncome5;

  /// No description provided for @enterAValidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount.'**
  String get enterAValidAmount;

  /// No description provided for @eGDecemberPayout.
  ///
  /// In en, this message translates to:
  /// **'e.g. December payout'**
  String get eGDecemberPayout;

  /// No description provided for @editIncome.
  ///
  /// In en, this message translates to:
  /// **'Edit income'**
  String get editIncome;

  /// No description provided for @exchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Exchange rate'**
  String get exchangeRate;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @yieldSchedule.
  ///
  /// In en, this message translates to:
  /// **'Yield & schedule'**
  String get yieldSchedule;

  /// No description provided for @autoAddIncome.
  ///
  /// In en, this message translates to:
  /// **'Auto-add income'**
  String get autoAddIncome;

  /// No description provided for @deleteSubscription2.
  ///
  /// In en, this message translates to:
  /// **'Delete Subscription?'**
  String get deleteSubscription2;

  /// No description provided for @thisStopsTheRecurringYieldSchedule.
  ///
  /// In en, this message translates to:
  /// **'This stops the recurring yield schedule only. Your certificate, principal balance, and past payment history remain untouched.'**
  String get thisStopsTheRecurringYieldSchedule;

  /// No description provided for @deleteSubscription3.
  ///
  /// In en, this message translates to:
  /// **'Delete Subscription'**
  String get deleteSubscription3;

  /// No description provided for @rate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rate;

  /// No description provided for @expected.
  ///
  /// In en, this message translates to:
  /// **'Expected'**
  String get expected;

  /// No description provided for @dueToday3.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get dueToday3;

  /// No description provided for @matured.
  ///
  /// In en, this message translates to:
  /// **'Matured'**
  String get matured;

  /// No description provided for @stopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get stopped;

  /// No description provided for @recorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get recorded;

  /// No description provided for @autoAddOn.
  ///
  /// In en, this message translates to:
  /// **'Auto-add ON'**
  String get autoAddOn;

  /// No description provided for @expectedYieldIsInformationalMoneyFlow.
  ///
  /// In en, this message translates to:
  /// **'Expected yield is informational — Money Flow updates only when a payout is recorded.'**
  String get expectedYieldIsInformationalMoneyFlow;

  /// No description provided for @recordIncome6.
  ///
  /// In en, this message translates to:
  /// **'Record income'**
  String get recordIncome6;

  /// No description provided for @certificateMatured.
  ///
  /// In en, this message translates to:
  /// **'Certificate matured'**
  String get certificateMatured;

  /// No description provided for @leaveIt.
  ///
  /// In en, this message translates to:
  /// **'Leave it'**
  String get leaveIt;

  /// No description provided for @transferPrincipalToGoal.
  ///
  /// In en, this message translates to:
  /// **'Transfer principal to goal'**
  String get transferPrincipalToGoal;

  /// No description provided for @startANewCertificate.
  ///
  /// In en, this message translates to:
  /// **'Start a new certificate'**
  String get startANewCertificate;

  /// No description provided for @maturedPrincipalFullyTransferred.
  ///
  /// In en, this message translates to:
  /// **'Matured — principal fully transferred.'**
  String get maturedPrincipalFullyTransferred;

  /// No description provided for @linkedSavingsGoals.
  ///
  /// In en, this message translates to:
  /// **'Linked savings goals'**
  String get linkedSavingsGoals;

  /// No description provided for @linkToGoal.
  ///
  /// In en, this message translates to:
  /// **'Link to goal'**
  String get linkToGoal;

  /// No description provided for @noGoalsLinkedYetLinkingCounts.
  ///
  /// In en, this message translates to:
  /// **'No goals linked yet. Linking counts this certificate toward a goal without moving money or double-counting.'**
  String get noGoalsLinkedYetLinkingCounts;

  /// No description provided for @unlink.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get unlink;

  /// No description provided for @scheduleDetails.
  ///
  /// In en, this message translates to:
  /// **'Schedule & Details'**
  String get scheduleDetails;

  /// No description provided for @invalidChooseAnother.
  ///
  /// In en, this message translates to:
  /// **'Invalid — choose another'**
  String get invalidChooseAnother;

  /// No description provided for @started.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get started;

  /// No description provided for @noEndDate.
  ///
  /// In en, this message translates to:
  /// **'No end date'**
  String get noEndDate;

  /// No description provided for @deleteSubscription4.
  ///
  /// In en, this message translates to:
  /// **'Delete Subscription'**
  String get deleteSubscription4;

  /// No description provided for @paymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get paymentHistory;

  /// No description provided for @noReceivedPayoutsYet.
  ///
  /// In en, this message translates to:
  /// **'No received payouts yet.'**
  String get noReceivedPayoutsYet;

  /// No description provided for @auto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get auto;

  /// No description provided for @linkCertificateToAGoal.
  ///
  /// In en, this message translates to:
  /// **'Link certificate to a goal'**
  String get linkCertificateToAGoal;

  /// No description provided for @createSavingsGoal.
  ///
  /// In en, this message translates to:
  /// **'Create savings goal'**
  String get createSavingsGoal;

  /// No description provided for @savingsGoal.
  ///
  /// In en, this message translates to:
  /// **'Savings goal'**
  String get savingsGoal;

  /// No description provided for @confirmLink.
  ///
  /// In en, this message translates to:
  /// **'Confirm link'**
  String get confirmLink;

  /// No description provided for @transferPrincipalToGoal2.
  ///
  /// In en, this message translates to:
  /// **'Transfer principal to goal'**
  String get transferPrincipalToGoal2;

  /// No description provided for @destinationGoalAccount.
  ///
  /// In en, this message translates to:
  /// **'Destination goal / account'**
  String get destinationGoalAccount;

  /// No description provided for @goal.
  ///
  /// In en, this message translates to:
  /// **' (Goal)'**
  String get goal;

  /// No description provided for @selectADestinationAccount.
  ///
  /// In en, this message translates to:
  /// **'Select a destination account'**
  String get selectADestinationAccount;

  /// No description provided for @enterAValidAmountUpTo.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount up to the certificate principal'**
  String get enterAValidAmountUpTo;

  /// No description provided for @confirmTransfer2.
  ///
  /// In en, this message translates to:
  /// **'Confirm transfer'**
  String get confirmTransfer2;

  /// No description provided for @oneMoreThing.
  ///
  /// In en, this message translates to:
  /// **'One more thing'**
  String get oneMoreThing;

  /// No description provided for @addMoneyNow.
  ///
  /// In en, this message translates to:
  /// **'Add money now'**
  String get addMoneyNow;

  /// No description provided for @aOneTimeAmountYouVe.
  ///
  /// In en, this message translates to:
  /// **'A one-time amount you\'ve already set aside.'**
  String get aOneTimeAmountYouVe;

  /// No description provided for @backItWithGoldOrA.
  ///
  /// In en, this message translates to:
  /// **'Back it with gold or a certificate'**
  String get backItWithGoldOrA;

  /// No description provided for @nothingMovesTheGoalJustCounts.
  ///
  /// In en, this message translates to:
  /// **'Nothing moves — the goal just counts what you already have.'**
  String get nothingMovesTheGoalJustCounts;

  /// No description provided for @iLlDoThisLater.
  ///
  /// In en, this message translates to:
  /// **'I\'ll do this later'**
  String get iLlDoThisLater;

  /// No description provided for @addMoneyToGoal.
  ///
  /// In en, this message translates to:
  /// **'Add money to goal'**
  String get addMoneyToGoal;

  /// No description provided for @deductsFromTheSelectedAccountAnd.
  ///
  /// In en, this message translates to:
  /// **'Deducts from the selected account and adds to your goal without changing Net Worth.'**
  String get deductsFromTheSelectedAccountAnd;

  /// No description provided for @setsAsideCashAlreadyHeldOutside.
  ///
  /// In en, this message translates to:
  /// **'Sets aside cash already held outside tracked accounts.'**
  String get setsAsideCashAlreadyHeldOutside;

  /// No description provided for @addToGoal.
  ///
  /// In en, this message translates to:
  /// **'Add to goal'**
  String get addToGoal;

  /// No description provided for @enterAValidAmountGreaterThan.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount greater than zero.'**
  String get enterAValidAmountGreaterThan;

  /// No description provided for @enterAValidExchangeRate2.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid exchange rate.'**
  String get enterAValidExchangeRate2;

  /// No description provided for @deductFromAnExistingAccount.
  ///
  /// In en, this message translates to:
  /// **'Deduct from an existing account'**
  String get deductFromAnExistingAccount;

  /// No description provided for @withdrawFromGoal.
  ///
  /// In en, this message translates to:
  /// **'Withdraw from goal'**
  String get withdrawFromGoal;

  /// No description provided for @withdrawToAccount.
  ///
  /// In en, this message translates to:
  /// **'Withdraw to account'**
  String get withdrawToAccount;

  /// No description provided for @amountExceedsDirectCashAvailableIn.
  ///
  /// In en, this message translates to:
  /// **'Amount exceeds direct cash available in this goal.'**
  String get amountExceedsDirectCashAvailableIn;

  /// No description provided for @noLiquidAccountAvailableToReceive.
  ///
  /// In en, this message translates to:
  /// **'No liquid account available to receive funds.'**
  String get noLiquidAccountAvailableToReceive;

  /// No description provided for @optionalNote.
  ///
  /// In en, this message translates to:
  /// **'Optional note'**
  String get optionalNote;

  /// No description provided for @spendFromGoal.
  ///
  /// In en, this message translates to:
  /// **'Spend from goal'**
  String get spendFromGoal;

  /// No description provided for @recordSpend.
  ///
  /// In en, this message translates to:
  /// **'Record spend'**
  String get recordSpend;

  /// No description provided for @expenseCategory.
  ///
  /// In en, this message translates to:
  /// **'Expense category'**
  String get expenseCategory;

  /// No description provided for @optionalNote2.
  ///
  /// In en, this message translates to:
  /// **'Optional note'**
  String get optionalNote2;

  /// No description provided for @backGoalWithGoldOrA.
  ///
  /// In en, this message translates to:
  /// **'Back goal with gold or a certificate'**
  String get backGoalWithGoldOrA;

  /// No description provided for @nothingMovesTheGoalJustCounts2.
  ///
  /// In en, this message translates to:
  /// **'Nothing moves — the goal just counts what you already have without changing balances or Net Worth.'**
  String get nothingMovesTheGoalJustCounts2;

  /// No description provided for @countIt.
  ///
  /// In en, this message translates to:
  /// **'Count it'**
  String get countIt;

  /// No description provided for @certificateOrGoldAsset.
  ///
  /// In en, this message translates to:
  /// **'Certificate or gold asset'**
  String get certificateOrGoldAsset;

  /// No description provided for @gold.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get gold;

  /// No description provided for @certificate.
  ///
  /// In en, this message translates to:
  /// **'Certificate'**
  String get certificate;

  /// No description provided for @legacySavingsAccountsAreDeletedFrom.
  ///
  /// In en, this message translates to:
  /// **'Legacy savings accounts are deleted from account settings.'**
  String get legacySavingsAccountsAreDeletedFrom;

  /// No description provided for @thisGoalWillBeDeletedAnd.
  ///
  /// In en, this message translates to:
  /// **'This goal will be deleted and any linked certificates or gold will be unlinked without affecting their balances.'**
  String get thisGoalWillBeDeletedAnd;

  /// No description provided for @deleteGoal.
  ///
  /// In en, this message translates to:
  /// **'Delete goal'**
  String get deleteGoal;

  /// No description provided for @noLiquidAccountAvailableToReturn.
  ///
  /// In en, this message translates to:
  /// **'No liquid account available to return funds to.'**
  String get noLiquidAccountAvailableToReturn;

  /// No description provided for @returnFundsTo.
  ///
  /// In en, this message translates to:
  /// **'Return funds to'**
  String get returnFundsTo;

  /// No description provided for @editSavingsGoal.
  ///
  /// In en, this message translates to:
  /// **'Edit savings goal'**
  String get editSavingsGoal;

  /// No description provided for @enterAGoalName.
  ///
  /// In en, this message translates to:
  /// **'Enter a goal name'**
  String get enterAGoalName;

  /// No description provided for @enterAValidTargetAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid target amount'**
  String get enterAValidTargetAmount;

  /// No description provided for @goalName.
  ///
  /// In en, this message translates to:
  /// **'Goal name'**
  String get goalName;

  /// No description provided for @backGoalWithACertificate.
  ///
  /// In en, this message translates to:
  /// **'Back goal with a certificate'**
  String get backGoalWithACertificate;

  /// No description provided for @nothingMovesTheGoalCountsThe.
  ///
  /// In en, this message translates to:
  /// **'Nothing moves — the goal counts the linked certificate without changing balances or Net Worth.'**
  String get nothingMovesTheGoalCountsThe;

  /// No description provided for @bankCertificate.
  ///
  /// In en, this message translates to:
  /// **'Bank certificate'**
  String get bankCertificate;

  /// No description provided for @overdue3.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue3;

  /// No description provided for @behindSchedule.
  ///
  /// In en, this message translates to:
  /// **'Behind schedule'**
  String get behindSchedule;

  /// No description provided for @notStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get notStarted;

  /// No description provided for @backedByAssets.
  ///
  /// In en, this message translates to:
  /// **'Backed by assets'**
  String get backedByAssets;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @onTrack.
  ///
  /// In en, this message translates to:
  /// **'On track'**
  String get onTrack;

  /// No description provided for @youCanChangeTheDateOr.
  ///
  /// In en, this message translates to:
  /// **'You can change the date or add more money.'**
  String get youCanChangeTheDateOr;

  /// No description provided for @addMoneyOrLinkAnAsset.
  ///
  /// In en, this message translates to:
  /// **'Add money or link an asset to start this goal.'**
  String get addMoneyOrLinkAnAsset;

  /// No description provided for @linkedAssetsCountTowardProgressWithout.
  ///
  /// In en, this message translates to:
  /// **'Linked assets count toward progress without moving money.'**
  String get linkedAssetsCountTowardProgressWithout;

  /// No description provided for @editGoal.
  ///
  /// In en, this message translates to:
  /// **'Edit goal'**
  String get editGoal;

  /// No description provided for @savingsGoal2.
  ///
  /// In en, this message translates to:
  /// **'Savings goal · '**
  String get savingsGoal2;

  /// No description provided for @lblOf.
  ///
  /// In en, this message translates to:
  /// **'of '**
  String get lblOf;

  /// No description provided for @setATargetAmount.
  ///
  /// In en, this message translates to:
  /// **'Set a target amount'**
  String get setATargetAmount;

  /// No description provided for @toSeeYourProgress.
  ///
  /// In en, this message translates to:
  /// **'To see your progress'**
  String get toSeeYourProgress;

  /// No description provided for @progress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progress;

  /// No description provided for @targetDate.
  ///
  /// In en, this message translates to:
  /// **'Target date'**
  String get targetDate;

  /// No description provided for @directCash.
  ///
  /// In en, this message translates to:
  /// **'Direct cash'**
  String get directCash;

  /// No description provided for @withdrawable.
  ///
  /// In en, this message translates to:
  /// **'Withdrawable'**
  String get withdrawable;

  /// No description provided for @linkedAssets.
  ///
  /// In en, this message translates to:
  /// **'Linked assets'**
  String get linkedAssets;

  /// No description provided for @backingOnly.
  ///
  /// In en, this message translates to:
  /// **'Backing only'**
  String get backingOnly;

  /// No description provided for @legacyAccount.
  ///
  /// In en, this message translates to:
  /// **'Legacy account: '**
  String get legacyAccount;

  /// No description provided for @newGoalCash.
  ///
  /// In en, this message translates to:
  /// **' · New goal cash: '**
  String get newGoalCash;

  /// No description provided for @loadingGoalDetails.
  ///
  /// In en, this message translates to:
  /// **'Loading goal details…'**
  String get loadingGoalDetails;

  /// No description provided for @couldNotLoadGoalRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load goal · Retry'**
  String get couldNotLoadGoalRetry;

  /// No description provided for @saveAbout.
  ///
  /// In en, this message translates to:
  /// **'Save about '**
  String get saveAbout;

  /// No description provided for @perMonth3.
  ///
  /// In en, this message translates to:
  /// **' per month'**
  String get perMonth3;

  /// No description provided for @addMoney.
  ///
  /// In en, this message translates to:
  /// **'Add money'**
  String get addMoney;

  /// No description provided for @linkAsset.
  ///
  /// In en, this message translates to:
  /// **'Link asset'**
  String get linkAsset;

  /// No description provided for @withdraw6.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw6;

  /// No description provided for @spend.
  ///
  /// In en, this message translates to:
  /// **'Spend'**
  String get spend;

  /// No description provided for @supportingAssets.
  ///
  /// In en, this message translates to:
  /// **'Supporting assets'**
  String get supportingAssets;

  /// No description provided for @linkCertificate.
  ///
  /// In en, this message translates to:
  /// **'Link certificate'**
  String get linkCertificate;

  /// No description provided for @noAssetsLinkedToThisGoal.
  ///
  /// In en, this message translates to:
  /// **'No assets linked to this goal yet.'**
  String get noAssetsLinkedToThisGoal;

  /// No description provided for @recentActivity2.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get recentActivity2;

  /// No description provided for @noTransactionsRecordedOnThisGoal.
  ///
  /// In en, this message translates to:
  /// **'No transactions recorded on this goal yet.'**
  String get noTransactionsRecordedOnThisGoal;

  /// No description provided for @topUp7.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp7;

  /// No description provided for @withdraw7.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdraw7;

  /// No description provided for @externalExistingBalance.
  ///
  /// In en, this message translates to:
  /// **'External existing balance'**
  String get externalExistingBalance;

  /// No description provided for @incomingToSavingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Incoming to savings account'**
  String get incomingToSavingsAccount;

  /// No description provided for @outgoingFromSavingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Outgoing from savings account'**
  String get outgoingFromSavingsAccount;

  /// No description provided for @legacy.
  ///
  /// In en, this message translates to:
  /// **'Legacy'**
  String get legacy;

  /// No description provided for @goal2.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get goal2;

  /// No description provided for @readOnly.
  ///
  /// In en, this message translates to:
  /// **' · Read-only'**
  String get readOnly;

  /// No description provided for @reverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get reverse;

  /// No description provided for @totalSaved.
  ///
  /// In en, this message translates to:
  /// **'Total saved'**
  String get totalSaved;

  /// No description provided for @yourGoals.
  ///
  /// In en, this message translates to:
  /// **'Your goals'**
  String get yourGoals;

  /// No description provided for @noSavingsGoalsYetStartYour.
  ///
  /// In en, this message translates to:
  /// **'No savings goals yet. Start your first goal and track it clearly.'**
  String get noSavingsGoalsYetStartYour;

  /// No description provided for @overdue4.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue4;

  /// No description provided for @behind.
  ///
  /// In en, this message translates to:
  /// **'Behind'**
  String get behind;

  /// No description provided for @createGoal.
  ///
  /// In en, this message translates to:
  /// **'Create Goal'**
  String get createGoal;

  /// No description provided for @capitalAddedSuccessfully2.
  ///
  /// In en, this message translates to:
  /// **'Capital added successfully'**
  String get capitalAddedSuccessfully2;

  /// No description provided for @cannotUpdateAssetWhileOffline.
  ///
  /// In en, this message translates to:
  /// **'Cannot update asset while offline.'**
  String get cannotUpdateAssetWhileOffline;

  /// No description provided for @recordAnotherValueToSeeThe.
  ///
  /// In en, this message translates to:
  /// **'Record another value to see the chart'**
  String get recordAnotherValueToSeeThe;

  /// No description provided for @recent2.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent2;

  /// No description provided for @valueChange.
  ///
  /// In en, this message translates to:
  /// **'Value change'**
  String get valueChange;

  /// No description provided for @moveMoneyFromAWalletInto.
  ///
  /// In en, this message translates to:
  /// **'Move money from a wallet into the fund'**
  String get moveMoneyFromAWalletInto;

  /// No description provided for @moveMoneyFromTheFundBack.
  ///
  /// In en, this message translates to:
  /// **'Move money from the fund back to a wallet'**
  String get moveMoneyFromTheFundBack;

  /// No description provided for @recordItsCurrentValueToTrack.
  ///
  /// In en, this message translates to:
  /// **'Record its current value to track gains or losses'**
  String get recordItsCurrentValueToTrack;

  /// No description provided for @addTransaction2.
  ///
  /// In en, this message translates to:
  /// **'Add Transaction'**
  String get addTransaction2;

  /// No description provided for @recordOperatingIncomeOrExpenseIn.
  ///
  /// In en, this message translates to:
  /// **'Record operating income or expense in a wallet; market value stays the same'**
  String get recordOperatingIncomeOrExpenseIn;

  /// No description provided for @moveCapitalFromAFinancialAccount.
  ///
  /// In en, this message translates to:
  /// **'Move capital from a financial account into this asset without assuming market change'**
  String get moveCapitalFromAFinancialAccount;

  /// No description provided for @withdrawRecoverableCapitalFromThisAsset.
  ///
  /// In en, this message translates to:
  /// **'Withdraw recoverable capital from this asset back into a financial account'**
  String get withdrawRecoverableCapitalFromThisAsset;

  /// No description provided for @recordTheCurrentMarketValueManually.
  ///
  /// In en, this message translates to:
  /// **'Record the current market value manually without moving money'**
  String get recordTheCurrentMarketValueManually;

  /// No description provided for @yearlyValueEstimate.
  ///
  /// In en, this message translates to:
  /// **'Yearly value estimate'**
  String get yearlyValueEstimate;

  /// No description provided for @movesOnlyWhenYouRecordIt.
  ///
  /// In en, this message translates to:
  /// **'Moves only when you record it'**
  String get movesOnlyWhenYouRecordIt;

  /// No description provided for @anEstimateTheRecordedValueStays.
  ///
  /// In en, this message translates to:
  /// **'An estimate; the recorded value stays unchanged'**
  String get anEstimateTheRecordedValueStays;

  /// No description provided for @recordTheValueYourselfAndChoose.
  ///
  /// In en, this message translates to:
  /// **'Record the value yourself and choose a reminder'**
  String get recordTheValueYourselfAndChoose;

  /// No description provided for @recordMoneyEarnedByThisAsset.
  ///
  /// In en, this message translates to:
  /// **'Record money earned by this asset in a wallet'**
  String get recordMoneyEarnedByThisAsset;

  /// No description provided for @payRunningCostsFromAWallet.
  ///
  /// In en, this message translates to:
  /// **'Pay running costs from a wallet; asset value stays the same'**
  String get payRunningCostsFromAWallet;

  /// No description provided for @setWhatItIsWorthToday.
  ///
  /// In en, this message translates to:
  /// **'Set what it is worth today to record a gain or loss'**
  String get setWhatItIsWorthToday;

  /// No description provided for @recordTheSaleAndKeepIts.
  ///
  /// In en, this message translates to:
  /// **'Record the sale and keep its history archived'**
  String get recordTheSaleAndKeepIts;

  /// No description provided for @removeTheAssetAndChooseWhat.
  ///
  /// In en, this message translates to:
  /// **'Remove the asset and choose what happens to its value'**
  String get removeTheAssetAndChooseWhat;

  /// No description provided for @indicativeEstimate.
  ///
  /// In en, this message translates to:
  /// **'Indicative estimate'**
  String get indicativeEstimate;

  /// No description provided for @recordManually.
  ///
  /// In en, this message translates to:
  /// **'Record manually'**
  String get recordManually;

  /// No description provided for @yearlyEstimate.
  ///
  /// In en, this message translates to:
  /// **'Yearly estimate'**
  String get yearlyEstimate;

  /// No description provided for @n3Months.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get n3Months;

  /// No description provided for @n6Months.
  ///
  /// In en, this message translates to:
  /// **'6 months'**
  String get n6Months;

  /// No description provided for @never2.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get never2;

  /// No description provided for @up3.
  ///
  /// In en, this message translates to:
  /// **'Up'**
  String get up3;

  /// No description provided for @down3.
  ///
  /// In en, this message translates to:
  /// **'Down'**
  String get down3;

  /// No description provided for @howValueUpdates.
  ///
  /// In en, this message translates to:
  /// **'How value updates'**
  String get howValueUpdates;

  /// No description provided for @yearlyChange.
  ///
  /// In en, this message translates to:
  /// **'Yearly change'**
  String get yearlyChange;

  /// No description provided for @year.
  ///
  /// In en, this message translates to:
  /// **'% / year'**
  String get year;

  /// No description provided for @estimatedToday.
  ///
  /// In en, this message translates to:
  /// **'Estimated today'**
  String get estimatedToday;

  /// No description provided for @basedOnLastRecorded.
  ///
  /// In en, this message translates to:
  /// **'Based on last recorded'**
  String get basedOnLastRecorded;

  /// No description provided for @movesOnlyWhenYouRecordIt2.
  ///
  /// In en, this message translates to:
  /// **'Moves only when you record it'**
  String get movesOnlyWhenYouRecordIt2;

  /// No description provided for @currentRecordedValue.
  ///
  /// In en, this message translates to:
  /// **'Current recorded value'**
  String get currentRecordedValue;

  /// No description provided for @valueUpdateReminder.
  ///
  /// In en, this message translates to:
  /// **'Value update reminder'**
  String get valueUpdateReminder;

  /// No description provided for @yourRecordedValueCountsTowardNet.
  ///
  /// In en, this message translates to:
  /// **'Your recorded value counts toward net worth, while the yearly estimate is for preview only and does not change it.'**
  String get yourRecordedValueCountsTowardNet;

  /// No description provided for @enterARateAbove0And.
  ///
  /// In en, this message translates to:
  /// **'Enter a rate above 0% and at most 100%'**
  String get enterARateAbove0And;

  /// No description provided for @purchaseAddedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Purchase added successfully'**
  String get purchaseAddedSuccessfully;

  /// No description provided for @operationRecordedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Operation recorded successfully'**
  String get operationRecordedSuccessfully;

  /// No description provided for @allAccounts5.
  ///
  /// In en, this message translates to:
  /// **'All accounts'**
  String get allAccounts5;

  /// No description provided for @failedToLoadMoneyFlow.
  ///
  /// In en, this message translates to:
  /// **'Failed to load money flow'**
  String get failedToLoadMoneyFlow;

  /// No description provided for @lblIn.
  ///
  /// In en, this message translates to:
  /// **'In'**
  String get lblIn;

  /// No description provided for @out.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get out;

  /// No description provided for @byCycle.
  ///
  /// In en, this message translates to:
  /// **'BY CYCLE'**
  String get byCycle;

  /// No description provided for @yourCycleHistoryBuildsUpFrom.
  ///
  /// In en, this message translates to:
  /// **'Your cycle history builds up from next cycle.'**
  String get yourCycleHistoryBuildsUpFrom;

  /// No description provided for @dailySpending.
  ///
  /// In en, this message translates to:
  /// **'Daily spending'**
  String get dailySpending;

  /// No description provided for @failedToLoadDailySpending.
  ///
  /// In en, this message translates to:
  /// **'Failed to load daily spending'**
  String get failedToLoadDailySpending;

  /// No description provided for @noEarlierCycleToCompareAgainst.
  ///
  /// In en, this message translates to:
  /// **'No earlier cycle to compare against yet'**
  String get noEarlierCycleToCompareAgainst;

  /// No description provided for @aboveYourUsualDay.
  ///
  /// In en, this message translates to:
  /// **'Above your usual day'**
  String get aboveYourUsualDay;

  /// No description provided for @usualDay.
  ///
  /// In en, this message translates to:
  /// **'Usual day'**
  String get usualDay;

  /// No description provided for @notEnoughPastDataForA.
  ///
  /// In en, this message translates to:
  /// **'Not enough past data for a usual-spending line'**
  String get notEnoughPastDataForA;

  /// No description provided for @day1.
  ///
  /// In en, this message translates to:
  /// **'Day 1'**
  String get day1;

  /// No description provided for @soFar.
  ///
  /// In en, this message translates to:
  /// **'So far'**
  String get soFar;

  /// No description provided for @usualByNow.
  ///
  /// In en, this message translates to:
  /// **'Usual by now'**
  String get usualByNow;

  /// No description provided for @onTrackFor.
  ///
  /// In en, this message translates to:
  /// **'On track for'**
  String get onTrackFor;

  /// No description provided for @whatIsPace.
  ///
  /// In en, this message translates to:
  /// **'What is Pace?'**
  String get whatIsPace;

  /// No description provided for @yourRunningTotalThisCycleAgainst.
  ///
  /// In en, this message translates to:
  /// **'Your running total this cycle, against what you had normally spent by the same day over your last 2 cycles.\n\nCycles vary between 28 and 31 days, so they\'re lined up by day number rather than by date. Above the dashed line means you\'re spending faster than usual, with time left to change it.'**
  String get yourRunningTotalThisCycleAgainst;

  /// No description provided for @incomeBreakdown2.
  ///
  /// In en, this message translates to:
  /// **'Income breakdown'**
  String get incomeBreakdown2;

  /// No description provided for @failedToLoadIncomeBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Failed to load income breakdown'**
  String get failedToLoadIncomeBreakdown;

  /// No description provided for @whereItGoes2.
  ///
  /// In en, this message translates to:
  /// **'Where it goes'**
  String get whereItGoes2;

  /// No description provided for @savings.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get savings;

  /// No description provided for @whereItComesFrom.
  ///
  /// In en, this message translates to:
  /// **'Where it comes from'**
  String get whereItComesFrom;

  /// No description provided for @noIncomeRecordedThisMonth.
  ///
  /// In en, this message translates to:
  /// **'No income recorded this month'**
  String get noIncomeRecordedThisMonth;

  /// No description provided for @tapARowToSeeIts.
  ///
  /// In en, this message translates to:
  /// **'Tap a row to see its transactions.'**
  String get tapARowToSeeIts;

  /// No description provided for @whatChanged.
  ///
  /// In en, this message translates to:
  /// **'What changed'**
  String get whatChanged;

  /// No description provided for @failedToLoadChanges.
  ///
  /// In en, this message translates to:
  /// **'Failed to load changes'**
  String get failedToLoadChanges;

  /// No description provided for @nothingToCompareYetOnceYou.
  ///
  /// In en, this message translates to:
  /// **'Nothing to compare yet. Once you have a full cycle behind you, this shows what moved.'**
  String get nothingToCompareYetOnceYou;

  /// No description provided for @whatIsThis.
  ///
  /// In en, this message translates to:
  /// **'What is this?'**
  String get whatIsThis;

  /// No description provided for @eachCategoryThisCycleAgainstThe.
  ///
  /// In en, this message translates to:
  /// **'Each category this cycle against the same category last cycle. Bars to the right rose, bars to the left fell.\n\nSorted by how much each moved in money, not by percentage. A category that doubled from a small base moves less than a big one that rose a little.'**
  String get eachCategoryThisCycleAgainstThe;

  /// No description provided for @cached3.
  ///
  /// In en, this message translates to:
  /// **'Cached'**
  String get cached3;

  /// No description provided for @partial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get partial;

  /// No description provided for @loadingWealth.
  ///
  /// In en, this message translates to:
  /// **'Loading wealth...'**
  String get loadingWealth;

  /// No description provided for @couldNotLoadWealthData.
  ///
  /// In en, this message translates to:
  /// **'Could not load wealth data'**
  String get couldNotLoadWealthData;

  /// No description provided for @noSpendableAccountsYet.
  ///
  /// In en, this message translates to:
  /// **'No spendable accounts yet'**
  String get noSpendableAccountsYet;

  /// No description provided for @expectedCertificateYieldNotYetReceived.
  ///
  /// In en, this message translates to:
  /// **'Expected certificate yield (not yet received)'**
  String get expectedCertificateYieldNotYetReceived;

  /// No description provided for @addedToMoneyFlowIncomeOnly.
  ///
  /// In en, this message translates to:
  /// **'Added to Money Flow Income only when actually received'**
  String get addedToMoneyFlowIncomeOnly;

  /// No description provided for @loadingWealthHistory.
  ///
  /// In en, this message translates to:
  /// **'Loading wealth history...'**
  String get loadingWealthHistory;

  /// No description provided for @failedToLoadWealthHistory.
  ///
  /// In en, this message translates to:
  /// **'Failed to load wealth history'**
  String get failedToLoadWealthHistory;

  /// No description provided for @currentValueOnlyNoHistoricalTrend.
  ///
  /// In en, this message translates to:
  /// **'Current value only — no historical trend yet'**
  String get currentValueOnlyNoHistoricalTrend;

  /// No description provided for @noHistoricalTrendDataYet.
  ///
  /// In en, this message translates to:
  /// **'No historical trend data yet'**
  String get noHistoricalTrendDataYet;

  /// No description provided for @transferBetweenAccounts.
  ///
  /// In en, this message translates to:
  /// **'Transfer between accounts'**
  String get transferBetweenAccounts;

  /// No description provided for @deleteGoalNamed.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"'**
  String deleteGoalNamed(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
