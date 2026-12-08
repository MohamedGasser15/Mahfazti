enum BudgetApplyScope {
  thisMonth('this_month'),
  fromNowOn('from_now_on');

  const BudgetApplyScope(this.apiValue);
  final String apiValue;
}

class BudgetDto {
  final double monthlyBudget;
  final bool isMonthlyBudgetSet;
  final double currentSpending;
  final double otherSpending;
  final double remainingToSpend;
  final int unbudgetedCategoriesCount;
  final double unassignedBudgetAmount;
  final String baseCurrency;
  final int month;
  final int year;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final int billingCycleStartDay;
  final int? pendingBillingCycleStartDay;
  final DateTime? pendingBillingCycleEffectiveFrom;
  final bool hasUnconvertedCurrencies;
  final List<CategoryBudgetDto> categoryBudgets;
  final List<GroupBudgetDto> groupBudgets;

  BudgetDto({
    required this.monthlyBudget,
    this.isMonthlyBudgetSet = false,
    required this.currentSpending,
    this.otherSpending = 0.0,
    double? remainingToSpend,
    this.unbudgetedCategoriesCount = 0,
    this.unassignedBudgetAmount = 0.0,
    this.baseCurrency = 'EGP',
    int? month,
    int? year,
    this.periodStart,
    this.periodEnd,
    this.billingCycleStartDay = 1,
    this.pendingBillingCycleStartDay,
    this.pendingBillingCycleEffectiveFrom,
    this.hasUnconvertedCurrencies = false,
    required this.categoryBudgets,
    this.groupBudgets = const [],
  }) : remainingToSpend =
           remainingToSpend ??
           (isMonthlyBudgetSet ? (monthlyBudget - currentSpending) : 0.0),
       month = month ?? DateTime.now().month,
       year = year ?? DateTime.now().year;

  factory BudgetDto.fromJson(Map<String, dynamic> json) {
    final monthly = (json['monthlyBudget'] as num?)?.toDouble() ?? 0.0;
    final isSet = (json['isMonthlyBudgetSet'] as bool?) ?? (monthly > 0.0);
    final spending = (json['currentSpending'] as num?)?.toDouble() ?? 0.0;
    return BudgetDto(
      monthlyBudget: monthly,
      isMonthlyBudgetSet: isSet,
      currentSpending: spending,
      otherSpending: (json['otherSpending'] as num?)?.toDouble() ?? 0.0,
      remainingToSpend:
          (json['remainingToSpend'] as num?)?.toDouble() ??
          (isSet ? (monthly - spending) : 0.0),
      unbudgetedCategoriesCount:
          (json['unbudgetedCategoriesCount'] as num?)?.toInt() ?? 0,
      unassignedBudgetAmount:
          (json['unassignedBudgetAmount'] as num?)?.toDouble() ?? 0.0,
      baseCurrency: (json['baseCurrency'] as String?) ?? 'EGP',
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      periodStart: json['periodStart'] != null
          ? DateTime.tryParse(json['periodStart'].toString())
          : null,
      periodEnd: json['periodEnd'] != null
          ? DateTime.tryParse(json['periodEnd'].toString())
          : null,
      billingCycleStartDay:
          (json['billingCycleStartDay'] as num?)?.toInt() ?? 1,
      pendingBillingCycleStartDay: (json['pendingBillingCycleStartDay'] as num?)
          ?.toInt(),
      pendingBillingCycleEffectiveFrom:
          json['pendingBillingCycleEffectiveFrom'] != null
          ? DateTime.tryParse(
              json['pendingBillingCycleEffectiveFrom'].toString(),
            )
          : null,
      hasUnconvertedCurrencies:
          (json['hasUnconvertedCurrencies'] as bool?) ?? false,
      categoryBudgets:
          (json['categoryBudgets'] as List?)
              ?.map((e) => CategoryBudgetDto.fromJson(e))
              .toList() ??
          [],
      groupBudgets:
          (json['groupBudgets'] as List?)
              ?.map((e) => GroupBudgetDto.fromJson(e))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() => {
    'monthlyBudget': monthlyBudget,
    'isMonthlyBudgetSet': isMonthlyBudgetSet,
    'currentSpending': currentSpending,
    'otherSpending': otherSpending,
    'remainingToSpend': remainingToSpend,
    'unbudgetedCategoriesCount': unbudgetedCategoriesCount,
    'unassignedBudgetAmount': unassignedBudgetAmount,
    'baseCurrency': baseCurrency,
    'month': month,
    'year': year,
    if (periodStart != null) 'periodStart': periodStart!.toIso8601String(),
    if (periodEnd != null) 'periodEnd': periodEnd!.toIso8601String(),
    'billingCycleStartDay': billingCycleStartDay,
    if (pendingBillingCycleStartDay != null)
      'pendingBillingCycleStartDay': pendingBillingCycleStartDay,
    if (pendingBillingCycleEffectiveFrom != null)
      'pendingBillingCycleEffectiveFrom': pendingBillingCycleEffectiveFrom!
          .toIso8601String(),
    'hasUnconvertedCurrencies': hasUnconvertedCurrencies,
    'categoryBudgets': categoryBudgets.map((e) => e.toJson()).toList(),
    'groupBudgets': groupBudgets.map((e) => e.toJson()).toList(),
  };

  BudgetDto copyWith({
    double? monthlyBudget,
    bool? isMonthlyBudgetSet,
    double? currentSpending,
    double? otherSpending,
    double? remainingToSpend,
    int? unbudgetedCategoriesCount,
    double? unassignedBudgetAmount,
    String? baseCurrency,
    int? month,
    int? year,
    DateTime? periodStart,
    DateTime? periodEnd,
    int? billingCycleStartDay,
    int? pendingBillingCycleStartDay,
    DateTime? pendingBillingCycleEffectiveFrom,
    bool? hasUnconvertedCurrencies,
    List<CategoryBudgetDto>? categoryBudgets,
    List<GroupBudgetDto>? groupBudgets,
  }) {
    final nextMonthly = monthlyBudget ?? this.monthlyBudget;
    final nextSet = isMonthlyBudgetSet ?? this.isMonthlyBudgetSet;
    final nextSpending = currentSpending ?? this.currentSpending;
    return BudgetDto(
      monthlyBudget: nextMonthly,
      isMonthlyBudgetSet: nextSet,
      currentSpending: nextSpending,
      otherSpending: otherSpending ?? this.otherSpending,
      remainingToSpend:
          remainingToSpend ?? (nextSet ? (nextMonthly - nextSpending) : 0.0),
      unbudgetedCategoriesCount:
          unbudgetedCategoriesCount ?? this.unbudgetedCategoriesCount,
      unassignedBudgetAmount:
          unassignedBudgetAmount ?? this.unassignedBudgetAmount,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      month: month ?? this.month,
      year: year ?? this.year,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
      billingCycleStartDay: billingCycleStartDay ?? this.billingCycleStartDay,
      pendingBillingCycleStartDay:
          pendingBillingCycleStartDay ?? this.pendingBillingCycleStartDay,
      pendingBillingCycleEffectiveFrom:
          pendingBillingCycleEffectiveFrom ??
          this.pendingBillingCycleEffectiveFrom,
      hasUnconvertedCurrencies:
          hasUnconvertedCurrencies ?? this.hasUnconvertedCurrencies,
      categoryBudgets: categoryBudgets ?? this.categoryBudgets,
      groupBudgets: groupBudgets ?? this.groupBudgets,
    );
  }

  /// Default empty budget when user has not configured any budget yet.
  static BudgetDto defaultSeed({int? month, int? year}) {
    return BudgetDto(
      monthlyBudget: 0.0,
      isMonthlyBudgetSet: false,
      currentSpending: 0.0,
      month: month,
      year: year,
      categoryBudgets: const [],
      groupBudgets: const [],
    );
  }
}

class CategoryBudgetDto {
  final int id;
  final int categoryId;
  final String categoryNameAr;
  final String categoryNameEn;
  final double budget;
  final double spent;
  final String? groupId;
  final String? groupName;
  final bool isCustomCategory;

  CategoryBudgetDto({
    required this.id,
    required this.categoryId,
    required this.categoryNameAr,
    required this.categoryNameEn,
    required this.budget,
    required this.spent,
    this.groupId,
    this.groupName,
    this.isCustomCategory = false,
  });

  factory CategoryBudgetDto.fromJson(Map<String, dynamic> json) {
    return CategoryBudgetDto(
      id: json['id'] ?? 0,
      categoryId: json['categoryId'] ?? 0,
      categoryNameAr: json['categoryNameAr'] ?? '',
      categoryNameEn: json['categoryNameEn'] ?? '',
      budget:
          (json['budgetAmount'] as num?)?.toDouble() ??
          (json['budget'] as num?)?.toDouble() ??
          0.0,
      spent: (json['spent'] as num?)?.toDouble() ?? 0.0,
      groupId: json['groupId'] as String?,
      groupName: json['groupName'] as String?,
      isCustomCategory: (json['isCustomCategory'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'categoryId': categoryId,
    'categoryNameAr': categoryNameAr,
    'categoryNameEn': categoryNameEn,
    'budgetAmount': budget,
    'budget': budget,
    'spent': spent,
    if (groupId != null) 'groupId': groupId,
    if (groupName != null) 'groupName': groupName,
    'isCustomCategory': isCustomCategory,
  };

  CategoryBudgetDto copyWith({
    int? id,
    int? categoryId,
    String? categoryNameAr,
    String? categoryNameEn,
    double? budget,
    double? spent,
    String? groupId,
    String? groupName,
    bool? isCustomCategory,
    bool clearGroup = false,
  }) {
    return CategoryBudgetDto(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      categoryNameAr: categoryNameAr ?? this.categoryNameAr,
      categoryNameEn: categoryNameEn ?? this.categoryNameEn,
      budget: budget ?? this.budget,
      spent: spent ?? this.spent,
      groupId: clearGroup ? null : (groupId ?? this.groupId),
      groupName: clearGroup ? null : (groupName ?? this.groupName),
      isCustomCategory: isCustomCategory ?? this.isCustomCategory,
    );
  }
}

class GroupBudgetDto {
  final int id;
  final String groupId;
  final String groupName;
  final double budgetAmount;
  final double spent;
  final int colorValue;
  final int iconIndex;
  final List<int> categoryIds;

  const GroupBudgetDto({
    this.id = 0,
    required this.groupId,
    required this.groupName,
    this.budgetAmount = 0.0,
    this.spent = 0.0,
    this.colorValue = 0xFF6366F1,
    this.iconIndex = 0,
    this.categoryIds = const [],
  });

  factory GroupBudgetDto.fromJson(Map<String, dynamic> json) {
    return GroupBudgetDto(
      id: (json['id'] as num?)?.toInt() ?? 0,
      groupId: json['groupId']?.toString() ?? '',
      groupName: json['groupName']?.toString() ?? '',
      budgetAmount: (json['budgetAmount'] as num?)?.toDouble() ?? 0.0,
      spent: (json['spent'] as num?)?.toDouble() ?? 0.0,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF6366F1,
      iconIndex: (json['iconIndex'] as num?)?.toInt() ?? 0,
      categoryIds:
          (json['categoryIds'] as List?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'groupId': groupId,
    'groupName': groupName,
    'budgetAmount': budgetAmount,
    'spent': spent,
    'colorValue': colorValue,
    'iconIndex': iconIndex,
    'categoryIds': categoryIds,
  };
}

class BillingCyclePreviewDto {
  final int startDay;
  final DateTime currentPeriodStart;
  final DateTime currentPeriodEnd;
  final DateTime nextPeriodStart;
  final DateTime nextPeriodEnd;
  final int? pendingStartDay;
  final DateTime? pendingEffectiveFrom;

  const BillingCyclePreviewDto({
    required this.startDay,
    required this.currentPeriodStart,
    required this.currentPeriodEnd,
    required this.nextPeriodStart,
    required this.nextPeriodEnd,
    this.pendingStartDay,
    this.pendingEffectiveFrom,
  });

  factory BillingCyclePreviewDto.fromJson(Map<String, dynamic> json) {
    return BillingCyclePreviewDto(
      startDay: (json['startDay'] as num?)?.toInt() ?? 1,
      currentPeriodStart:
          DateTime.tryParse(json['currentPeriodStart']?.toString() ?? '') ??
          DateTime.now(),
      currentPeriodEnd:
          DateTime.tryParse(json['currentPeriodEnd']?.toString() ?? '') ??
          DateTime.now(),
      nextPeriodStart:
          DateTime.tryParse(json['nextPeriodStart']?.toString() ?? '') ??
          DateTime.now(),
      nextPeriodEnd:
          DateTime.tryParse(json['nextPeriodEnd']?.toString() ?? '') ??
          DateTime.now(),
      pendingStartDay: (json['pendingStartDay'] as num?)?.toInt(),
      pendingEffectiveFrom: json['pendingEffectiveFrom'] != null
          ? DateTime.tryParse(json['pendingEffectiveFrom'].toString())
          : null,
    );
  }
}
