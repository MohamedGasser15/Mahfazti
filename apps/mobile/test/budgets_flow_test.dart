import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/constants/currency_constants.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/budget_models.dart';
import 'package:my_wallet/features/wallet/data/models/category_group_model.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_group_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/data/repositories/wallet_repository.dart';
import 'package:my_wallet/features/wallet/presentation/screens/budgets_tab.dart';
import 'package:my_wallet/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCategoryRepository extends CategoryRepository {
  final List<Category> createdCategories = [];
  final List<int> deletedIds = [];
  int _nextId = 900;

  @override
  Future<Category> createCategory(String nameAr, String nameEn) async {
    final cat = Category(
      id: _nextId++,
      nameAr: nameAr,
      nameEn: nameEn,
      type: 'Expense',
      icon: 'layers',
      isActive: true,
    );
    createdCategories.add(cat);
    return cat;
  }

  @override
  Future<void> deleteCategory(int id) async {
    deletedIds.add(id);
  }
}

class _FakeBudgetRepository extends WalletRepository {
  final Map<String, BudgetDto> budgetsByMonth = {};
  _FakeCategoryRepository? categoryRepository;
  bool shouldFailCategoryUpdate = false;
  bool shouldFailGroupUpdate = false;
  int? lastUpdatedCategoryId;
  double? lastUpdatedCategoryAmount;
  String? lastUpdatedGroupId;
  double? lastUpdatedGroupAmount;
  final List<double> categoryUpdateHistory = [];
  final List<double> atomicCategoryAmounts = [];
  BudgetApplyScope? lastMonthlyScope;
  double? lastMonthlyAmount;
  int? lastPreviewStartDay;
  int? lastTransactionsCategoryId;

  String _key(int year, int month) => '$year-$month';

  @override
  Future<BudgetDto> getBudget({
    int? month,
    int? year,
    int? tzOffsetMinutes,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    final now = DateTime.now();
    final m = month ?? now.month;
    final y = year ?? now.year;
    return budgetsByMonth[_key(y, m)] ??
        BudgetDto.defaultSeed(month: m, year: y);
  }

  @override
  Future<BudgetDto> updateMonthlyBudget(
    double amount, {
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
    int? tzOffsetMinutes,
  }) async {
    final now = DateTime.now();
    final m = month ?? now.month;
    final y = year ?? now.year;
    lastMonthlyScope = scope;
    lastMonthlyAmount = amount;
    final existing =
        budgetsByMonth[_key(y, m)] ?? BudgetDto.defaultSeed(month: m, year: y);
    final updated = existing.copyWith(
      monthlyBudget: amount,
      isMonthlyBudgetSet: amount > 0,
      remainingToSpend: amount - existing.currentSpending,
    );
    budgetsByMonth[_key(y, m)] = updated;
    return updated;
  }

  @override
  Future<BudgetDto> updateCategoryBudget(
    int categoryId,
    double amount, {
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
    int? tzOffsetMinutes,
  }) async {
    if (shouldFailCategoryUpdate) {
      throw Exception('Failed to save category budget');
    }
    final now = DateTime.now();
    final m = month ?? now.month;
    final y = year ?? now.year;
    lastUpdatedCategoryId = categoryId;
    lastUpdatedCategoryAmount = amount;
    categoryUpdateHistory.add(amount);
    final existing =
        budgetsByMonth[_key(y, m)] ?? BudgetDto.defaultSeed(month: m, year: y);
    final nextCats = existing.categoryBudgets
        .map((c) => c.categoryId == categoryId ? c.copyWith(budget: amount) : c)
        .toList();
    final updated = existing.copyWith(categoryBudgets: nextCats);
    budgetsByMonth[_key(y, m)] = updated;
    return updated;
  }

  @override
  Future<BudgetDto> updateGroupBudget(
    String groupId,
    double amount, {
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
    int? tzOffsetMinutes,
  }) async {
    if (shouldFailGroupUpdate) {
      throw Exception('Failed to save group budget');
    }
    lastUpdatedGroupId = groupId;
    lastUpdatedGroupAmount = amount;
    final now = DateTime.now();
    final m = month ?? now.month;
    final y = year ?? now.year;
    final existing =
        budgetsByMonth[_key(y, m)] ?? BudgetDto.defaultSeed(month: m, year: y);
    final nextGroups = existing.groupBudgets
        .map(
          (g) => g.groupId == groupId
              ? GroupBudgetDto(
                  id: g.id,
                  groupId: g.groupId,
                  groupName: g.groupName,
                  budgetAmount: amount,
                  spent: g.spent,
                  colorValue: g.colorValue,
                  iconIndex: g.iconIndex,
                  categoryIds: g.categoryIds,
                )
              : g,
        )
        .toList();
    final updated = existing.copyWith(groupBudgets: nextGroups);
    budgetsByMonth[_key(y, m)] = updated;
    return updated;
  }

  @override
  Future<int> applyBudgetCategoryMutation({
    int? categoryId,
    String? nameAr,
    String? nameEn,
    bool changeGroup = false,
    String? groupId,
    double? categoryBudget,
    String? groupBudgetGroupId,
    double? groupBudget,
    int? month,
    int? year,
    BudgetApplyScope scope = BudgetApplyScope.thisMonth,
  }) async {
    final now = DateTime.now();
    final key = _key(year ?? now.year, month ?? now.month);
    final before = budgetsByMonth[key];
    final id =
        categoryId ??
        (await categoryRepository!.createCategory(nameAr!, nameEn!)).id;
    try {
      if (changeGroup) {
        await CategoryGroupService.assignCategoryToGroup(id, groupId);
      }
      if (categoryBudget != null) {
        atomicCategoryAmounts.add(categoryBudget);
        await updateCategoryBudget(
          id,
          categoryBudget,
          month: month,
          year: year,
          scope: scope,
        );
      }
      if (groupBudget != null && groupBudgetGroupId != null) {
        await updateGroupBudget(
          groupBudgetGroupId,
          groupBudget,
          month: month,
          year: year,
          scope: scope,
        );
      }
      return id;
    } catch (_) {
      if (before != null) budgetsByMonth[key] = before;
      if (categoryId == null) {
        categoryRepository!.createdCategories.removeWhere((c) => c.id == id);
      }
      rethrow;
    }
  }

  @override
  Future<BillingCyclePreviewDto> getBillingCyclePreview({
    int? startDay,
    int? tzOffsetMinutes,
  }) async {
    final day = startDay ?? 1;
    lastPreviewStartDay = day;
    return BillingCyclePreviewDto(
      startDay: day,
      currentPeriodStart: DateTime(2026, 3, day.clamp(1, 31)),
      currentPeriodEnd: DateTime(2026, 4, 30, 23, 59, 59),
      nextPeriodStart: DateTime(2026, 5, 1),
      nextPeriodEnd: DateTime(2026, 5, 31, 23, 59, 59),
    );
  }

  @override
  Future<BillingCyclePreviewDto> updateBillingCycle({
    required int startDay,
    required bool startNow,
    int? tzOffsetMinutes,
  }) async {
    return BillingCyclePreviewDto(
      startDay: startDay,
      currentPeriodStart: DateTime(2026, 3, startDay.clamp(1, 31)),
      currentPeriodEnd: DateTime(2026, 4, 30, 23, 59, 59),
      nextPeriodStart: DateTime(2026, 5, 1),
      nextPeriodEnd: DateTime(2026, 5, 31, 23, 59, 59),
    );
  }

  @override
  Future<TransactionListResponse> getTransactions({
    int page = 1,
    int pageSize = 20,
    DateTime? fromDate,
    DateTime? toDate,
    String? type,
    int? categoryId,
    int? accountId,
    String? searchQuery,
    RequestPriority priority = RequestPriority.normal,
  }) async {
    lastTransactionsCategoryId = categoryId;
    return TransactionListResponse(
      transactions: [
        WalletTransaction(
          id: 1,
          userId: '19',
          title: 'Morning Espresso',
          description: null,
          amount: 125.0,
          transactionDate: DateTime.now(),
          type: 'Expense',
          categoryId: categoryId ?? 2,
          categoryNameAr: 'طعام ومشروبات',
          categoryNameEn: 'Food & Drinks',
          accountId: 1,
          accountName: 'Cash Wallet',
        ),
      ],
      totalCount: 1,
      page: 1,
      pageSize: pageSize,
      totalPages: 1,
    );
  }
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump(const Duration(milliseconds: 350));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump(const Duration(milliseconds: 350));
}

Widget _wrapApp(
  Widget child, {
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.light,
}) {
  return MaterialApp(
    locale: locale,
    themeMode: themeMode,
    theme: ThemeData.light(useMaterial3: true),
    darkTheme: ThemeData.dark(useMaterial3: true),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final secureStorageMock = <String, String>{};

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (MethodCall call) async {
            final args =
                (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
            final key = args['key']?.toString();
            switch (call.method) {
              case 'read':
                return key != null ? secureStorageMock[key] : null;
              case 'write':
                if (key != null) {
                  secureStorageMock[key] = args['value']?.toString() ?? '';
                }
                return null;
              case 'delete':
                if (key != null) secureStorageMock.remove(key);
                return null;
              case 'deleteAll':
                secureStorageMock.clear();
                return null;
              default:
                return null;
            }
          },
        );
    SharedPreferences.setMockInitialValues({'currency': 'EGP'});
    await SharedPrefs.init();
  });

  setUp(() async {
    secureStorageMock.clear();
    SharedDataLayer.instance = SharedDataLayer();
    await WalletCacheService.invalidateScopedBudget();
    final prefs = await SharedPreferences.getInstance();
    for (final key
        in prefs
            .getKeys()
            .where((key) => key.startsWith('cache_budget_'))
            .toList()) {
      await prefs.remove(key);
    }
    await SharedPrefs.setCurrency('EGP');
  });

  testWidgets(
    'Budget explains excluded foreign currency and reconciles other spending',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 0,
        currentSpending: 175,
        otherSpending: 75,
        hasUnconvertedCurrencies: true,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 0,
            categoryId: 1,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            budget: 0,
            spent: 100,
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      expect(
        find.byKey(const Key('budget_unconverted_warning')),
        findsOneWidget,
      );
      expect(find.textContaining('spending total may be incomplete'), findsOneWidget);
      expect(find.byKey(const Key('budget_other_spending')), findsOneWidget);
      expect(find.text('Other spending'), findsOneWidget);
      expect(find.textContaining('hidden categories'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('budget_other_spending')),
          matching: find.textContaining('75'),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'Setting category budget without total limit keeps all categories visible',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 0,
        isMonthlyBudgetSet: false,
        currentSpending: 250,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 0,
            categoryId: 2,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            budget: 0,
            spent: 150,
          ),
          CategoryBudgetDto(
            id: 0,
            categoryId: 3,
            categoryNameAr: 'مواصلات',
            categoryNameEn: 'Transport',
            budget: 0,
            spent: 100,
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('Set'), findsNWidgets(3));

      // Tap "Set" on the first category (Food), skipping the empty hero card's "Set"
      await tester.tap(find.text('Set').at(1));
      await _pumpFrames(tester);

      expect(
        tester.widget<TextField>(find.byType(TextField).first).autofocus,
        isTrue,
      );
      await tester.enterText(find.byType(TextField).first, '1500');
      await tester.tap(find.text('Save'));
      await _pumpFrames(tester);

      // Confirm apply scope modal
      expect(find.text('This month only'), findsOneWidget);
      await tester.tap(find.text('This month only'));
      await _pumpFrames(tester);

      expect(repo.lastUpdatedCategoryId, 2);
      expect(repo.lastUpdatedCategoryAmount, 1500.0);
      // Both Food (now with limit) and Transport (still unbudgeted) stay visible!
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'Category budget save failure keeps old value and does not show optimistic success',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository()..shouldFailCategoryUpdate = true;
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 300,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 10,
            categoryId: 2,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            budget: 1500,
            spent: 300,
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      expect(find.textContaining('1,500'), findsWidgets);

      // Tapping row directly opens the budget input sheet
      await tester.tap(find.text('Food'));
      await _pumpFrames(tester);

      await tester.enterText(find.byType(TextField).first, '2500');
      await tester.tap(find.text('Save'));
      await _pumpFrames(tester);
      if (find.text('This month only').evaluate().isNotEmpty) {
        await tester.tap(find.text('This month only'));
        await _pumpFrames(tester);
      }

      // Old value preserved, 2,500 is NOT shown
      expect(find.textContaining('1,500'), findsWidgets);
      expect(find.textContaining('2,500'), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'Month navigation switches period and never displays another month cache',
    (tester) async {
      final now = DateTime.now();
      final prev = DateTime(now.year, now.month - 1, 1);
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 1200,
        month: now.month,
        year: now.year,
        categoryBudgets: const [],
      );
      repo.budgetsByMonth['${prev.year}-${prev.month}'] = BudgetDto(
        monthlyBudget: 8000,
        isMonthlyBudgetSet: true,
        currentSpending: 3400,
        month: prev.month,
        year: prev.year,
        categoryBudgets: const [],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      // Remaining = 5000 - 1200 = 3,800
      expect(find.textContaining('3,800'), findsWidgets);

      await tester.tap(find.byKey(const Key('budget_prev_month_btn')));
      await _pumpFrames(tester);

      // Previous month remaining = 8000 - 3400 = 4,600
      expect(find.textContaining('4,600'), findsWidgets);
      expect(find.textContaining('3,800'), findsNothing);
    },
  );

  testWidgets(
    'Monthly budget edit offers This month only vs From now on scope',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 1000,
        month: now.month,
        year: now.year,
        categoryBudgets: const [],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      await tester.tap(find.text('Left to spend'));
      await _pumpFrames(tester);

      await tester.enterText(find.byType(TextField).first, '6500');
      await tester.tap(find.byType(ElevatedButton).first);
      await _pumpFrames(tester);

      expect(find.text('This month only'), findsOneWidget);
      expect(find.text('From now on'), findsOneWidget);

      await tester.tap(find.text('From now on'));
      await _pumpFrames(tester);

      expect(repo.lastMonthlyScope, BudgetApplyScope.fromNowOn);
      expect(repo.lastMonthlyAmount, 6500.0);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'Group cap is counted once and budget amounts use the API currency',
    (tester) async {
      await SharedPrefs.setCurrency('USD');
      final now = DateTime.now();
      final group = CategoryGroup(
        id: 'grp-1',
        name: 'Living',
        colorValue: 0xFF6366F1,
        iconIndex: 0,
        createdAt: DateTime(2026, 1, 1),
      );
      await CategoryGroupService.saveGroup(group);
      await CategoryGroupService.assignCategoryToGroup(2, 'grp-1');

      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 6000,
        isMonthlyBudgetSet: true,
        currentSpending: 800,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 1,
            categoryId: 2,
            categoryNameAr: 'طعام',
            categoryNameEn: 'Food',
            budget: 500,
            spent: 400,
            groupId: 'grp-1',
          ),
        ],
        groupBudgets: [
          GroupBudgetDto(
            id: 99,
            groupId: 'grp-1',
            groupName: 'Living',
            budgetAmount: 2000,
            spent: 400,
            colorValue: 0xFF6366F1,
            iconIndex: 0,
            categoryIds: [2],
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      // Group header shows its own 2,000 cap, not child's 500
      expect(find.textContaining('2,000'), findsWidgets);
      expect(
        find.textContaining('Unassigned: ${currencySymbols['EGP']} 4,000'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Tapping category opens budget input prefilled & Arabic RTL Dark mode renders duplicate Custom badge',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 4000,
        isMonthlyBudgetSet: true,
        currentSpending: 500,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 1,
            categoryId: 2,
            categoryNameAr: 'تسوق',
            categoryNameEn: 'Shopping',
            budget: 1000,
            spent: 200,
            isCustomCategory: false,
          ),
          CategoryBudgetDto(
            id: 2,
            categoryId: 52,
            categoryNameAr: 'تسوق',
            categoryNameEn: 'Shopping',
            budget: 0,
            spent: 50,
            isCustomCategory: true,
          ),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(
          BudgetsTab(repository: repo),
          locale: const Locale('ar'),
          themeMode: ThemeMode.dark,
        ),
      );
      await _pumpFrames(tester);

      expect(find.text('المتبقي للصرف'), findsOneWidget);
      expect(find.text('تسوق'), findsNWidgets(2));
      expect(find.text('مخصصة'), findsOneWidget);

      await tester.ensureVisible(find.text('تسوق').first);
      await tester.pump();
      await tester.tap(find.text('تسوق').first);
      await _pumpFrames(tester);

      final textField = tester.widget<TextField>(find.byType(TextField).last);
      expect(textField.controller?.text, '1,000');
    },
  );

  testWidgets(
    'Header month pill and empty card respect RTL and LTR directions',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto.defaultSeed(
        month: now.month,
        year: now.year,
      );

      // 1. RTL (Arabic)
      await tester.pumpWidget(
        _wrapApp(
          BudgetsTab(repository: repo),
          locale: const Locale('ar'),
          themeMode: ThemeMode.dark,
        ),
      );
      await _pumpFrames(tester);

      final prevRtlDx = tester
          .getCenter(find.byKey(const Key('budget_prev_month_btn')))
          .dx;
      final nextRtlDx = tester
          .getCenter(find.byKey(const Key('budget_next_month_btn')))
          .dx;
      expect(prevRtlDx, greaterThan(nextRtlDx));
      expect(find.text('بلا حد'), findsOneWidget);
      expect(find.text('تحديد'), findsOneWidget);
      final noCapRtlDx = tester.getCenter(find.text('بلا حد')).dx;
      final spendingRtlDx = tester.getCenter(find.textContaining('مصروف')).dx;
      expect(noCapRtlDx, lessThan(spendingRtlDx));

      // 2. LTR (English)
      await tester.pumpWidget(
        _wrapApp(
          BudgetsTab(repository: repo),
          locale: const Locale('en'),
          themeMode: ThemeMode.light,
        ),
      );
      await _pumpFrames(tester);

      final prevLtrDx = tester
          .getCenter(find.byKey(const Key('budget_prev_month_btn')))
          .dx;
      final nextLtrDx = tester
          .getCenter(find.byKey(const Key('budget_next_month_btn')))
          .dx;
      expect(prevLtrDx, lessThan(nextLtrDx));
      expect(find.text('No cap'), findsOneWidget);
      expect(find.text('Set'), findsOneWidget);
      final noCapLtrDx = tester.getCenter(find.text('No cap')).dx;
      final spendingLtrDx = tester
          .getCenter(find.textContaining('spending'))
          .dx;
      expect(noCapLtrDx, greaterThan(spendingLtrDx));
    },
  );

  testWidgets(
    'All and No Budget filters show unbudgeted spent and filter groups consistently',
    (tester) async {
      final now = DateTime.now();
      await CategoryGroupService.saveGroup(
        CategoryGroup(
          id: 'grp-food',
          name: 'Food & Drinks',
          colorValue: 0xFFF97316,
          iconIndex: 0,
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      await CategoryGroupService.saveGroup(
        CategoryGroup(
          id: 'grp-bills',
          name: 'Bills',
          colorValue: 0xFF6366F1,
          iconIndex: 4,
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      await CategoryGroupService.assignCategoryToGroup(10, 'grp-food');
      await CategoryGroupService.assignCategoryToGroup(11, 'grp-food');
      await CategoryGroupService.assignCategoryToGroup(12, 'grp-bills');

      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 800,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 1,
            categoryId: 10,
            categoryNameAr: 'قهوة',
            categoryNameEn: 'Coffee',
            budget: 500,
            spent: 100,
            groupId: 'grp-food',
          ),
          CategoryBudgetDto(
            id: 2,
            categoryId: 11,
            categoryNameAr: 'بقالة',
            categoryNameEn: 'Groceries',
            budget: 0,
            spent: 300,
            groupId: 'grp-food',
          ),
          CategoryBudgetDto(
            id: 3,
            categoryId: 12,
            categoryNameAr: 'فواتير',
            categoryNameEn: 'Internet',
            budget: 400,
            spent: 400,
            groupId: 'grp-bills',
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      // In All filter, all 3 categories and both groups appear, plus unbudgeted spent
      expect(find.text('Coffee'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Internet'), findsOneWidget);
      expect(find.text('Bills'), findsOneWidget);
      expect(find.textContaining('300 spent'), findsOneWidget);

      // Switch to No Budget filter
      await tester.tap(find.byKey(const Key('budget_filter_no_budget')));
      await _pumpFrames(tester);

      expect(find.text('Groceries'), findsOneWidget);
      expect(find.textContaining('300 spent'), findsOneWidget);
      expect(find.text('Food & Drinks'), findsOneWidget);
      // Budgeted categories and fully-budgeted groups are hidden
      expect(find.text('Coffee'), findsNothing);
      expect(find.text('Internet'), findsNothing);
      expect(find.text('Bills'), findsNothing);
    },
  );

  testWidgets(
    'Group conflict alert offers raise group limit and keep current limit, and rolls back on failure',
    (tester) async {
      final now = DateTime.now();
      await CategoryGroupService.saveGroup(
        CategoryGroup(
          id: 'grp-food',
          name: 'Food & Drinks',
          colorValue: 0xFFF97316,
          iconIndex: 0,
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      await CategoryGroupService.assignCategoryToGroup(10, 'grp-food');
      await CategoryGroupService.assignCategoryToGroup(11, 'grp-food');

      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 200,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 1,
            categoryId: 10,
            categoryNameAr: 'قهوة',
            categoryNameEn: 'Coffee',
            budget: 800,
            spent: 100,
            groupId: 'grp-food',
          ),
          CategoryBudgetDto(
            id: 2,
            categoryId: 11,
            categoryNameAr: 'بقالة',
            categoryNameEn: 'Groceries',
            budget: 500,
            spent: 100,
            groupId: 'grp-food',
          ),
        ],
        groupBudgets: [
          GroupBudgetDto(
            id: 50,
            groupId: 'grp-food',
            groupName: 'Food & Drinks',
            budgetAmount: 1500,
            spent: 200,
            colorValue: 0xFFF97316,
            iconIndex: 0,
            categoryIds: [10, 11],
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      // Expand Food & Drinks if it wasn't the first group in SharedPreferences
      final foodHeader = find.text('Food & Drinks');
      if (foodHeader.evaluate().isNotEmpty) {
        await tester.ensureVisible(foodHeader.first);
        await tester.tap(foodHeader.first);
        await _pumpFrames(tester);
      }

      // Edit Groceries from 500 -> 1200 (children total = 800 + 1200 = 2000 > group limit 1500)
      await tester.ensureVisible(find.text('Groceries'));
      await tester.tap(find.text('Groceries'));
      await _pumpFrames(tester);
      await tester.enterText(find.byType(TextField).first, '1200');
      await tester.tap(find.text('Save'));
      await _pumpFrames(tester);

      // Conflict dialog appears with both options
      expect(find.text('Exceeds group budget'), findsOneWidget);
      expect(find.textContaining('Raise group limit'), findsOneWidget);
      expect(find.textContaining('Keep group limit'), findsOneWidget);

      // Choose Raise group limit -> scope sheet -> This month only
      await tester.tap(find.textContaining('Raise group limit'));
      await _pumpFrames(tester);
      await tester.tap(find.text('This month only'));
      await _pumpFrames(tester);

      expect(repo.lastUpdatedCategoryId, 11);
      expect(repo.lastUpdatedCategoryAmount, 1200.0);
      expect(repo.lastUpdatedGroupId, 'grp-food');
      expect(repo.lastUpdatedGroupAmount, 2000.0);

      // A failed atomic mutation must leave the previously saved cap intact.
      await tester.pump(const Duration(seconds: 4));
      repo.shouldFailGroupUpdate = true;
      repo.categoryUpdateHistory.clear();

      await tester.ensureVisible(find.text('Groceries'));
      await tester.tap(find.text('Groceries'));
      await _pumpFrames(tester);
      await tester.enterText(find.byType(TextField).first, '1800');
      await tester.tap(find.text('Save'));
      await _pumpFrames(tester);

      await tester.tap(find.textContaining('Raise group limit'));
      await _pumpFrames(tester);
      await tester.tap(find.text('This month only'));
      await _pumpFrames(tester);

      // The simulated endpoint restores its snapshot on failure.
      expect(repo.atomicCategoryAmounts.last, 1800.0);
      expect(
        repo.budgetsByMonth['${now.year}-${now.month}']!.categoryBudgets
            .firstWhere((c) => c.categoryId == 11)
            .budget,
        1200.0,
      );
    },
  );

  testWidgets(
    'Creating category from Budget calls CategoryRepository and assigns group',
    (tester) async {
      final now = DateTime.now();
      await CategoryGroupService.saveGroup(
        CategoryGroup(
          id: 'grp-food',
          name: 'Food & Drinks',
          colorValue: 0xFFF97316,
          iconIndex: 0,
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      final budgetRepo = _FakeBudgetRepository();
      final catRepo = _FakeCategoryRepository();
      budgetRepo.categoryRepository = catRepo;
      budgetRepo.budgetsByMonth['${now.year}-${now.month}'] =
          BudgetDto.defaultSeed(month: now.month, year: now.year);

      await tester.pumpWidget(
        _wrapApp(
          BudgetsTab(repository: budgetRepo, categoryRepository: catRepo),
        ),
      );
      await _pumpFrames(tester);

      // Open Android '+' menu -> New Category
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await _pumpFrames(tester);
      await tester.tap(find.text('New Category'));
      await _pumpFrames(tester);

      await tester.enterText(find.byType(TextField).first, 'Bakery');
      await tester.tap(find.byType(DropdownButton<String?>));
      await _pumpFrames(tester);
      await tester.tap(find.text('Food & Drinks').last);
      await _pumpFrames(tester);
      final saveBtn = find.byIcon(CupertinoIcons.checkmark).last;
      await tester.ensureVisible(saveBtn);
      await _pumpFrames(tester);
      await tester.tap(saveBtn);
      await _pumpFrames(tester);

      expect(catRepo.createdCategories.length, 1);
      expect(catRepo.createdCategories.first.nameEn, 'Bakery');
      final mappings = await CategoryGroupService.getCategoryGroupMappings();
      expect(mappings[catRepo.createdCategories.first.id], 'grp-food');
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'Expense sync notification refreshes BudgetsTab in background without full-screen spinner',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 200,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 1,
            categoryId: 10,
            categoryNameAr: 'قهوة',
            categoryNameEn: 'Coffee',
            budget: 1000,
            spent: 200,
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);
      expect(find.textContaining('200'), findsWidgets);

      // Simulate an expense added/edited/deleted via WalletDataSyncService
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 650,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 1,
            categoryId: 10,
            categoryNameAr: 'قهوة',
            categoryNameEn: 'Coffee',
            budget: 1000,
            spent: 650,
          ),
        ],
      );
      WalletDataSyncService.notifyDataChanged();
      await tester.pump();

      // Must keep existing UI visible without full-screen CircularProgressIndicator
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await _pumpFrames(tester);

      expect(find.textContaining('650'), findsWidgets);
    },
  );

  testWidgets(
    'BudgetsTab renders unconverted currency warning and OtherSpending card consistently',
    (tester) async {
      final now = DateTime.now();
      final repo = _FakeBudgetRepository();
      repo.budgetsByMonth['${now.year}-${now.month}'] = BudgetDto(
        monthlyBudget: 5000,
        isMonthlyBudgetSet: true,
        currentSpending: 225,
        otherSpending: 25,
        baseCurrency: 'EGP',
        hasUnconvertedCurrencies: true,
        month: now.month,
        year: now.year,
        categoryBudgets: [
          CategoryBudgetDto(
            id: 1,
            categoryId: 10,
            categoryNameAr: 'قهوة',
            categoryNameEn: 'Coffee',
            budget: 1000,
            spent: 200,
          ),
        ],
      );

      await tester.pumpWidget(_wrapApp(BudgetsTab(repository: repo)));
      await _pumpFrames(tester);

      expect(find.byKey(const Key('budget_unconverted_warning')), findsOneWidget);
      expect(find.byKey(const Key('budget_other_spending')), findsOneWidget);
      expect(find.text('Other spending'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('budget_other_spending')),
          matching: find.textContaining('25'),
        ),
        findsOneWidget,
      );
    },
  );
}
