using Microsoft.Extensions.Logging;
using Mahfazti.Core.DTOs.Budget;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Entities;

namespace Mahfazti.Core.Services
{
    public class BudgetService : IBudgetService
    {
        private readonly IRepository<UserBudget> _budgetRepository;
        private readonly IRepository<WalletTransaction> _transactionRepository;
        private readonly IRepository<Category> _categoryRepository;
        private readonly IRepository<CategoryBudget> _categoryBudgetRepository;
        private readonly IRepository<GroupBudget>? _groupBudgetRepository;
        private readonly IRepository<UserCategoryGroup>? _categoryGroupRepository;
        private readonly IRepository<BudgetBillingCycleRule>? _billingCycleRepository;
        private readonly ICategoryGroupService? _categoryGroupService;
        private readonly ICategoryService? _categoryService;
        private readonly ILogger<BudgetService> _logger;

        private static readonly string[] ExcludedTransactionTags =
        {
            "asset_purchase",
            "asset_capital",
            "asset_transfer",
            "balance_adjustment",
        };

        public BudgetService(
            IRepository<UserBudget> budgetRepository,
            IRepository<WalletTransaction> transactionRepository,
            IRepository<Category> categoryRepository,
            IRepository<CategoryBudget> categoryBudgetRepository,
            ILogger<BudgetService> logger,
            IRepository<GroupBudget>? groupBudgetRepository = null,
            IRepository<UserCategoryGroup>? categoryGroupRepository = null,
            IRepository<BudgetBillingCycleRule>? billingCycleRepository = null,
            ICategoryGroupService? categoryGroupService = null,
            ICategoryService? categoryService = null)
        {
            _budgetRepository = budgetRepository;
            _transactionRepository = transactionRepository;
            _categoryRepository = categoryRepository;
            _categoryBudgetRepository = categoryBudgetRepository;
            _logger = logger;
            _groupBudgetRepository = groupBudgetRepository;
            _categoryGroupRepository = categoryGroupRepository;
            _billingCycleRepository = billingCycleRepository;
            _categoryGroupService = categoryGroupService;
            _categoryService = categoryService;
        }

        private static int MonthKey(int year, int month) => (year * 12) + month;

        private static string NormalizeScope(string? scope)
        {
            if (string.Equals(scope, "from_now_on", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(scope, "fromNowOn", StringComparison.OrdinalIgnoreCase))
            {
                return "from_now_on";
            }
            return "this_month";
        }

        private static (int Month, int Year) ResolveTargetMonthYear(
            int? month,
            int? year,
            int? tzOffsetMinutes)
        {
            var localNow = DateTime.UtcNow.AddMinutes(tzOffsetMinutes ?? 0);
            var targetMonth = (month.HasValue && month.Value >= 1 && month.Value <= 12)
                ? month.Value
                : localNow.Month;
            var targetYear = (year.HasValue && year.Value >= 2000)
                ? year.Value
                : localNow.Year;
            return (targetMonth, targetYear);
        }

        public static (DateTime PeriodStartLocal, DateTime PeriodEndExclusiveLocal) ComputeCycleBoundsLocal(
            int year,
            int month,
            int startDay)
        {
            var clampedDay = Math.Clamp(startDay, 1, 31);
            var startDayInMonth = Math.Min(clampedDay, DateTime.DaysInMonth(year, month));
            var start = new DateTime(year, month, startDayInMonth, 0, 0, 0, DateTimeKind.Unspecified);

            var nextMonth = new DateTime(year, month, 1).AddMonths(1);
            var nextDayInMonth = Math.Min(clampedDay, DateTime.DaysInMonth(nextMonth.Year, nextMonth.Month));
            var endExclusive = new DateTime(nextMonth.Year, nextMonth.Month, nextDayInMonth, 0, 0, 0, DateTimeKind.Unspecified);

            return (start, endExclusive);
        }

        private async Task<(int ActiveStartDay, BudgetBillingCycleRule? PendingRule)> ResolveBillingCycleForPeriodAsync(
            string userId,
            int year,
            int month,
            int? tzOffsetMinutes)
        {
            if (_billingCycleRepository == null)
            {
                return (1, null);
            }

            var rules = (await _billingCycleRepository.GetAllAsync(
                filter: r => r.UserId == userId,
                orderBy: q => q.OrderBy(r => r.EffectiveFromDate).ThenBy(r => r.Id),
                isTracking: false
            )) ?? new List<BudgetBillingCycleRule>();

            if (rules.Count == 0)
            {
                return (1, null);
            }

            var periodEndOfMonth = new DateTime(year, month, DateTime.DaysInMonth(year, month));
            var activeRule = rules.LastOrDefault(r => r.EffectiveFromDate.Date <= periodEndOfMonth.Date);
            var activeStartDay = activeRule != null ? Math.Clamp(activeRule.StartDay, 1, 31) : 1;

            var localToday = DateTime.UtcNow.AddMinutes(tzOffsetMinutes ?? 0).Date;
            var pendingRule = rules.LastOrDefault(r => r.EffectiveFromDate.Date > localToday);
            return (activeStartDay, pendingRule);
        }

        public async Task<BudgetDto> GetBudgetAsync(
            string userId,
            int? month = null,
            int? year = null,
            int? tzOffsetMinutes = null)
        {
            var (targetMonth, targetYear) = ResolveTargetMonthYear(month, year, tzOffsetMinutes);
            var targetKey = MonthKey(targetYear, targetMonth);

            if (_categoryService != null)
            {
                await _categoryService.SeedDefaultCategoriesForUserAsync(userId);
            }
            if (_categoryGroupService != null)
            {
                await _categoryGroupService.EnsureDefaultGroupsForUserAsync(userId);
            }

            var (startDay, pendingRule) = await ResolveBillingCycleForPeriodAsync(
                userId,
                targetYear,
                targetMonth,
                tzOffsetMinutes);

            var (periodStartLocal, periodEndExclusiveLocal) = ComputeCycleBoundsLocal(
                targetYear,
                targetMonth,
                startDay);
            var periodEndInclusiveLocal = periodEndExclusiveLocal.AddDays(-1);

            var offset = tzOffsetMinutes ?? 0;
            var fromUtc = DateTime.SpecifyKind(periodStartLocal.AddMinutes(-offset), DateTimeKind.Utc);
            var toUtc = DateTime.SpecifyKind(periodEndExclusiveLocal.AddMinutes(-offset).AddTicks(-1), DateTimeKind.Utc);

            var allUserBudgets = (await _budgetRepository.GetAllAsync(
                filter: b => b.UserId == userId,
                orderBy: q => q.OrderBy(b => b.Year).ThenBy(b => b.Month).ThenBy(b => b.Id),
                isTracking: false
            )) ?? new List<UserBudget>();

            var explicitBudget = allUserBudgets.FirstOrDefault(
                b => b.Month == targetMonth && b.Year == targetYear);

            // Resolve monthly budget without ever backfilling older months before a rule existed:
            // 1) Explicit record for this month if present & set (or explicitly cleared via Scope/UpdatedAt).
            // 2) Otherwise latest "from_now_on" rule with (Year, Month) <= target.
            decimal monthlyBudget = 0m;
            bool isMonthlyBudgetSet = false;

            if (explicitBudget != null && (explicitBudget.IsMonthlyBudgetSet || explicitBudget.MonthlyBudget > 0m))
            {
                monthlyBudget = explicitBudget.MonthlyBudget;
                isMonthlyBudgetSet = monthlyBudget > 0m;
            }
            else if (explicitBudget == null)
            {
                var inheritedRule = allUserBudgets
                    .Where(b => string.Equals(b.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase) &&
                                MonthKey(b.Year, b.Month) <= targetKey &&
                                (b.IsMonthlyBudgetSet || b.MonthlyBudget > 0m))
                    .OrderByDescending(b => MonthKey(b.Year, b.Month))
                    .ThenByDescending(b => b.UpdatedAt ?? b.CreatedAt)
                    .FirstOrDefault();

                if (inheritedRule != null)
                {
                    monthlyBudget = inheritedRule.MonthlyBudget;
                    isMonthlyBudgetSet = monthlyBudget > 0m;
                }
            }

            // Transactions in period [fromUtc, toUtc]
            var transactions = (await _transactionRepository.GetAllAsync(
                filter: t => t.UserId == userId && !t.IsDeleted &&
                             t.TransactionDate >= fromUtc &&
                             t.TransactionDate <= toUtc,
                includeProperties: "Category",
                isTracking: false
            )) ?? new List<WalletTransaction>();

            bool hasUnconvertedCurrencies = false;
            decimal uncategorizedGross = 0m;
            decimal uncategorizedRefunds = 0m;
            decimal transferFeesTotal = 0m;
            var grossByCategory = new Dictionary<int, decimal>();
            var refundsByCategory = new Dictionary<int, decimal>();

            foreach (var t in transactions)
            {
                if (!string.IsNullOrWhiteSpace(t.Tags) &&
                    ExcludedTransactionTags.Any(tag =>
                        t.Tags.Contains(tag, StringComparison.OrdinalIgnoreCase)))
                {
                    continue;
                }

                decimal conversionRate;
                if (string.IsNullOrWhiteSpace(t.Currency) ||
                    string.Equals(t.Currency.Trim(), "EGP", StringComparison.OrdinalIgnoreCase))
                {
                    conversionRate = 1.0m;
                }
                else if (t.ExchangeRate > 0m)
                {
                    conversionRate = t.ExchangeRate;
                }
                else
                {
                    // Skip unconverted foreign transactions if they are expenses, refunds, or fee-bearing transfers
                    var isRelevant =
                        string.Equals(t.Type, "Withdrawal", StringComparison.OrdinalIgnoreCase) ||
                        string.Equals(t.Type, "Expense", StringComparison.OrdinalIgnoreCase) ||
                        (string.Equals(t.Type, "Transfer", StringComparison.OrdinalIgnoreCase) && t.TransferFee > 0m) ||
                        ((string.Equals(t.Type, "Deposit", StringComparison.OrdinalIgnoreCase) ||
                          string.Equals(t.Type, "Income", StringComparison.OrdinalIgnoreCase)) &&
                         ((!string.IsNullOrWhiteSpace(t.Tags) &&
                           t.Tags.Contains("refund", StringComparison.OrdinalIgnoreCase)) ||
                          (t.Category != null &&
                           !string.Equals(t.Category.Type, "Income", StringComparison.OrdinalIgnoreCase))));
                    if (isRelevant)
                    {
                        hasUnconvertedCurrencies = true;
                    }
                    continue;
                }

                // Transfers (including cc_repayment) exclude principal, but any TransferFee
                // leaves the user's wealth and is tracked under OtherSpending.
                if (string.Equals(t.Type, "Transfer", StringComparison.OrdinalIgnoreCase))
                {
                    if (t.TransferFee > 0m)
                    {
                        transferFeesTotal += Math.Round(t.TransferFee * conversionRate, 2, MidpointRounding.AwayFromZero);
                    }
                    continue;
                }

                var isExpense =
                    string.Equals(t.Type, "Withdrawal", StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(t.Type, "Expense", StringComparison.OrdinalIgnoreCase);

                var isRefundOnExpenseCategory =
                    (string.Equals(t.Type, "Deposit", StringComparison.OrdinalIgnoreCase) ||
                     string.Equals(t.Type, "Income", StringComparison.OrdinalIgnoreCase)) &&
                    ((!string.IsNullOrWhiteSpace(t.Tags) &&
                      t.Tags.Contains("refund", StringComparison.OrdinalIgnoreCase)) ||
                     (t.Category != null &&
                      !string.Equals(t.Category.Type, "Income", StringComparison.OrdinalIgnoreCase)));

                if (!isExpense && !isRefundOnExpenseCategory)
                {
                    continue;
                }

                if (isExpense)
                {
                    var totalExpenseInBase = Math.Round(
                        (t.Amount + Math.Max(0m, t.TransferFee)) * conversionRate,
                        2,
                        MidpointRounding.AwayFromZero);
                    if (t.CategoryId.HasValue)
                    {
                        grossByCategory[t.CategoryId.Value] =
                            grossByCategory.GetValueOrDefault(t.CategoryId.Value, 0m) + totalExpenseInBase;
                    }
                    else
                    {
                        uncategorizedGross += totalExpenseInBase;
                    }
                }
                else if (isRefundOnExpenseCategory)
                {
                    var refundInBase = Math.Round(t.Amount * conversionRate, 2, MidpointRounding.AwayFromZero);
                    if (t.CategoryId.HasValue)
                    {
                        refundsByCategory[t.CategoryId.Value] =
                            refundsByCategory.GetValueOrDefault(t.CategoryId.Value, 0m) + refundInBase;
                    }
                    else
                    {
                        uncategorizedRefunds += refundInBase;
                    }
                }
            }

            // Load category budgets for the explicit month (or inherit from latest from_now_on if no explicit budget exists)
            var categoryBudgetMap = new Dictionary<int, CategoryBudget>();
            int? sourceBudgetIdForCats = explicitBudget?.Id;
            if (!sourceBudgetIdForCats.HasValue)
            {
                var inheritedForCats = allUserBudgets
                    .Where(b => string.Equals(b.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase) &&
                                MonthKey(b.Year, b.Month) <= targetKey)
                    .OrderByDescending(b => MonthKey(b.Year, b.Month))
                    .ThenByDescending(b => b.UpdatedAt ?? b.CreatedAt)
                    .FirstOrDefault();
                sourceBudgetIdForCats = inheritedForCats?.Id;
            }

            if (sourceBudgetIdForCats.HasValue)
            {
                var catBudgets = (await _categoryBudgetRepository.GetAllAsync(
                    filter: cb => cb.UserBudgetId == sourceBudgetIdForCats.Value,
                    isTracking: false
                )) ?? new List<CategoryBudget>();

                foreach (var cb in catBudgets)
                {
                    categoryBudgetMap[cb.CategoryId] = cb;
                }
            }

            // Single source of truth aligned with CategoryService:
            // If user already owns categories (UserId == userId), show those without duplicating UserId == null defaults,
            // while preserving any system category referenced by existing transactions or budgets.
            var userHasOwnCategories = await _categoryRepository.AnyAsync(c => c.UserId == userId);
            var rawCategories = (await _categoryRepository.GetAllAsync(
                filter: c => (c.UserId == userId || c.UserId == null) &&
                             c.IsActive &&
                             c.Type != "Income",
                orderBy: q => q.OrderBy(c => c.DisplayOrder).ThenBy(c => c.NameEn).ThenBy(c => c.Id),
                isTracking: false
            )) ?? new List<Category>();

            var distinctCategories = rawCategories
                .Where(c => !userHasOwnCategories ||
                            c.UserId == userId ||
                            grossByCategory.ContainsKey(c.Id) ||
                            refundsByCategory.ContainsKey(c.Id) ||
                            categoryBudgetMap.ContainsKey(c.Id))
                .GroupBy(c => c.Id)
                .Select(g => g.First())
                .ToList();

            var spentByCategory = new Dictionary<int, decimal>();
            var categoryBudgetDtos = new List<CategoryBudgetDto>(distinctCategories.Count);

            foreach (var category in distinctCategories)
            {
                var gross = grossByCategory.GetValueOrDefault(category.Id, 0m);
                var refund = refundsByCategory.GetValueOrDefault(category.Id, 0m);
                var netSpent = Math.Max(0m, gross - refund);
                spentByCategory[category.Id] = netSpent;

                categoryBudgetMap.TryGetValue(category.Id, out var cb);
                var limit = cb?.BudgetAmount ?? 0m;

                categoryBudgetDtos.Add(new CategoryBudgetDto
                {
                    Id = cb?.Id ?? 0,
                    CategoryId = category.Id,
                    CategoryNameAr = category.NameAr,
                    CategoryNameEn = category.NameEn,
                    BudgetAmount = limit,
                    Spent = netSpent,
                    GroupId = category.GroupId,
                    IsCustomCategory = !string.IsNullOrWhiteSpace(category.UserId)
                });
            }

            // Single consistent refund accounting rule:
            // Refunds tied to an expense category reduce only that category's spend (clamped at 0),
            // so total CurrentSpending always matches sum(category.Spent) + any extra/uncategorized net spend.
            decimal extraCategorizedNet = 0m;
            foreach (var kvp in grossByCategory)
            {
                if (!spentByCategory.ContainsKey(kvp.Key))
                {
                    var refund = refundsByCategory.GetValueOrDefault(kvp.Key, 0m);
                    extraCategorizedNet += Math.Max(0m, kvp.Value - refund);
                }
            }

            var otherSpending = extraCategorizedNet
                + Math.Max(0m, uncategorizedGross - uncategorizedRefunds)
                + transferFeesTotal;
            var currentSpending = spentByCategory.Values.Sum() + otherSpending;

            // Group budgets (independent from sum of child category budgets)
            var groupBudgetDtos = new List<GroupBudgetDto>();
            var groupBudgetByGroupId = new Dictionary<string, GroupBudget>();

            if (_groupBudgetRepository != null && sourceBudgetIdForCats.HasValue)
            {
                var groupBudgets = (await _groupBudgetRepository.GetAllAsync(
                    filter: gb => gb.UserBudgetId == sourceBudgetIdForCats.Value,
                    isTracking: false
                )) ?? new List<GroupBudget>();

                foreach (var gb in groupBudgets)
                {
                    groupBudgetByGroupId[gb.GroupId] = gb;
                }
            }

            var groupsWithExplicitLimit = new HashSet<string>();
            if (_categoryGroupRepository != null)
            {
                var groups = (await _categoryGroupRepository.GetAllAsync(
                    filter: g => g.UserId == userId,
                    includeProperties: "Categories",
                    orderBy: q => q.OrderBy(g => g.DisplayOrder).ThenBy(g => g.CreatedAt),
                    isTracking: false
                )) ?? new List<UserCategoryGroup>();

                foreach (var group in groups)
                {
                    var memberCatIds = group.Categories?
                        .Where(c => c.IsActive && c.Type != "Income")
                        .Select(c => c.Id)
                        .Distinct()
                        .ToList() ?? new List<int>();

                    var groupSpent = memberCatIds.Sum(cid => spentByCategory.GetValueOrDefault(cid, 0m));
                    groupBudgetByGroupId.TryGetValue(group.Id, out var gb);
                    var groupLimit = gb?.BudgetAmount ?? 0m;
                    if (groupLimit > 0m)
                    {
                        groupsWithExplicitLimit.Add(group.Id);
                    }

                    groupBudgetDtos.Add(new GroupBudgetDto
                    {
                        Id = gb?.Id ?? 0,
                        GroupId = group.Id,
                        GroupName = group.Name,
                        BudgetAmount = groupLimit,
                        Spent = groupSpent,
                        ColorValue = group.ColorValue,
                        IconIndex = group.IconIndex,
                        CategoryIds = memberCatIds
                    });
                }
            }

            // Compute allocated budget without double-counting child categories under a group that has its own cap
            decimal allocatedAmount = groupBudgetDtos
                .Where(g => g.BudgetAmount > 0m)
                .Sum(g => g.BudgetAmount);

            allocatedAmount += categoryBudgetDtos
                .Where(c => c.BudgetAmount > 0m &&
                            (string.IsNullOrWhiteSpace(c.GroupId) || !groupsWithExplicitLimit.Contains(c.GroupId)))
                .Sum(c => c.BudgetAmount);

            var unbudgetedCount = categoryBudgetDtos.Count(c => c.BudgetAmount <= 0m);
            var remainingToSpend = isMonthlyBudgetSet ? (monthlyBudget - currentSpending) : 0m;
            var unassignedBudget = isMonthlyBudgetSet ? Math.Max(0m, monthlyBudget - allocatedAmount) : 0m;

            return new BudgetDto
            {
                MonthlyBudget = monthlyBudget,
                IsMonthlyBudgetSet = isMonthlyBudgetSet,
                CurrentSpending = currentSpending,
                OtherSpending = otherSpending,
                RemainingToSpend = remainingToSpend,
                UnbudgetedCategoriesCount = unbudgetedCount,
                UnassignedBudgetAmount = unassignedBudget,
                BaseCurrency = "EGP",
                Month = targetMonth,
                Year = targetYear,
                PeriodStart = periodStartLocal,
                PeriodEnd = periodEndInclusiveLocal,
                BillingCycleStartDay = startDay,
                PendingBillingCycleStartDay = pendingRule != null ? Math.Clamp(pendingRule.StartDay, 1, 31) : null,
                PendingBillingCycleEffectiveFrom = pendingRule?.EffectiveFromDate.Date,
                HasUnconvertedCurrencies = hasUnconvertedCurrencies,
                CategoryBudgets = categoryBudgetDtos,
                GroupBudgets = groupBudgetDtos
            };
        }

        private async Task<UserBudget> GetOrCreateUserBudgetForMonthAsync(
            string userId,
            int month,
            int year,
            string scope)
        {
            var budgetEntity = await _budgetRepository.GetAsync(
                filter: b => b.UserId == userId && b.Month == month && b.Year == year,
                isTracking: true
            );

            if (budgetEntity != null)
            {
                return budgetEntity;
            }

            // Carry forward inherited monthly budget & category/group budgets if a prior from_now_on rule exists
            var targetKey = MonthKey(year, month);
            var priorBudgets = (await _budgetRepository.GetAllAsync(
                filter: b => b.UserId == userId,
                isTracking: false
            )) ?? new List<UserBudget>();

            var inherited = priorBudgets
                .Where(b => string.Equals(b.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase) &&
                            MonthKey(b.Year, b.Month) < targetKey)
                .OrderByDescending(b => MonthKey(b.Year, b.Month))
                .ThenByDescending(b => b.UpdatedAt ?? b.CreatedAt)
                .FirstOrDefault();

            budgetEntity = new UserBudget
            {
                UserId = userId,
                Month = month,
                Year = year,
                MonthlyBudget = inherited?.MonthlyBudget ?? 0m,
                IsMonthlyBudgetSet = inherited?.IsMonthlyBudgetSet ?? false,
                Scope = scope,
                CreatedAt = DateTime.UtcNow
            };
            await _budgetRepository.CreateAsync(budgetEntity);

            if (inherited != null)
            {
                var inheritedCats = (await _categoryBudgetRepository.GetAllAsync(
                    filter: cb => cb.UserBudgetId == inherited.Id,
                    isTracking: false
                )) ?? new List<CategoryBudget>();
                foreach (var cb in inheritedCats)
                {
                    await _categoryBudgetRepository.CreateAsync(new CategoryBudget
                    {
                        UserBudgetId = budgetEntity.Id,
                        CategoryId = cb.CategoryId,
                        BudgetAmount = cb.BudgetAmount
                    });
                }

                if (_groupBudgetRepository != null)
                {
                    var inheritedGroups = (await _groupBudgetRepository.GetAllAsync(
                        filter: gb => gb.UserBudgetId == inherited.Id,
                        isTracking: false
                    )) ?? new List<GroupBudget>();
                    foreach (var gb in inheritedGroups)
                    {
                        await _groupBudgetRepository.CreateAsync(new GroupBudget
                        {
                            UserBudgetId = budgetEntity.Id,
                            GroupId = gb.GroupId,
                            BudgetAmount = gb.BudgetAmount
                        });
                    }
                }
            }

            return budgetEntity;
        }

        private async Task CarryForwardFromNowOnRuleToNextMonthAsync(
            string userId,
            UserBudget currentFromNowOn)
        {
            var nextDate = new DateTime(currentFromNowOn.Year, currentFromNowOn.Month, 1).AddMonths(1);
            while (true)
            {
                var existingNext = await _budgetRepository.GetAsync(
                    filter: b => b.UserId == userId && b.Month == nextDate.Month && b.Year == nextDate.Year,
                    isTracking: false
                );
                if (existingNext == null) break;
                if (string.Equals(existingNext.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase))
                {
                    return;
                }
                nextDate = nextDate.AddMonths(1);
            }

            var nextBudget = new UserBudget
            {
                UserId = userId,
                Month = nextDate.Month,
                Year = nextDate.Year,
                MonthlyBudget = currentFromNowOn.MonthlyBudget,
                IsMonthlyBudgetSet = currentFromNowOn.IsMonthlyBudgetSet,
                Scope = "from_now_on",
                CreatedAt = DateTime.UtcNow
            };
            await _budgetRepository.CreateAsync(nextBudget);

            var cats = (await _categoryBudgetRepository.GetAllAsync(
                filter: cb => cb.UserBudgetId == currentFromNowOn.Id,
                isTracking: false
            )) ?? new List<CategoryBudget>();
            foreach (var cb in cats)
            {
                await _categoryBudgetRepository.CreateAsync(new CategoryBudget
                {
                    UserBudgetId = nextBudget.Id,
                    CategoryId = cb.CategoryId,
                    BudgetAmount = cb.BudgetAmount
                });
            }

            if (_groupBudgetRepository != null)
            {
                var groups = (await _groupBudgetRepository.GetAllAsync(
                    filter: gb => gb.UserBudgetId == currentFromNowOn.Id,
                    isTracking: false
                )) ?? new List<GroupBudget>();
                foreach (var gb in groups)
                {
                    await _groupBudgetRepository.CreateAsync(new GroupBudget
                    {
                        UserBudgetId = nextBudget.Id,
                        GroupId = gb.GroupId,
                        BudgetAmount = gb.BudgetAmount
                    });
                }
            }
        }

        public async Task UpdateMonthlyBudgetAsync(
            string userId,
            decimal monthlyBudget,
            int? month = null,
            int? year = null,
            string scope = "this_month",
            int? tzOffsetMinutes = null)
        {
            if (monthlyBudget < 0)
            {
                throw new ArgumentException("Budget amount cannot be negative.");
            }

            var (targetMonth, targetYear) = ResolveTargetMonthYear(month, year, tzOffsetMinutes);
            var normalizedScope = NormalizeScope(scope);
            var isSet = monthlyBudget > 0m;
            var now = DateTime.UtcNow;

            var budgetEntity = await GetOrCreateUserBudgetForMonthAsync(
                userId,
                targetMonth,
                targetYear,
                normalizedScope);

            if (normalizedScope == "this_month" &&
                string.Equals(budgetEntity.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase))
            {
                await CarryForwardFromNowOnRuleToNextMonthAsync(userId, budgetEntity);
            }

            budgetEntity.MonthlyBudget = monthlyBudget;
            budgetEntity.IsMonthlyBudgetSet = isSet;
            budgetEntity.Scope = normalizedScope;
            budgetEntity.UpdatedAt = now;
            await _budgetRepository.UpdateAsync(budgetEntity);

            if (normalizedScope == "from_now_on")
            {
                // Update any existing future months (> target), NEVER altering past months (< target).
                var targetKey = MonthKey(targetYear, targetMonth);
                var futureBudgets = (await _budgetRepository.GetAllAsync(
                    filter: b => b.UserId == userId,
                    isTracking: true
                )) ?? new List<UserBudget>();

                foreach (var future in futureBudgets)
                {
                    if (MonthKey(future.Year, future.Month) > targetKey)
                    {
                        future.MonthlyBudget = monthlyBudget;
                        future.IsMonthlyBudgetSet = isSet;
                        future.Scope = "from_now_on";
                        future.UpdatedAt = now;
                        await _budgetRepository.UpdateAsync(future);
                    }
                }
            }
        }

        public async Task UpdateCategoryBudgetAsync(
            string userId,
            int categoryId,
            decimal budgetAmount,
            int? month = null,
            int? year = null,
            string scope = "this_month",
            int? tzOffsetMinutes = null)
        {
            if (budgetAmount < 0)
            {
                throw new ArgumentException("Category budget cannot be negative.");
            }

            var category = await _categoryRepository.GetAsync(
                filter: c => c.Id == categoryId && (c.UserId == userId || c.UserId == null) && c.IsActive,
                isTracking: false
            );
            if (category == null)
            {
                throw new KeyNotFoundException($"Category {categoryId} was not found.");
            }

            var (targetMonth, targetYear) = ResolveTargetMonthYear(month, year, tzOffsetMinutes);
            var normalizedScope = NormalizeScope(scope);

            // Auto-create UserBudget with IsMonthlyBudgetSet = false when user has not set a monthly cap yet
            var budgetEntity = await GetOrCreateUserBudgetForMonthAsync(
                userId,
                targetMonth,
                targetYear,
                normalizedScope);

            if (normalizedScope == "this_month" &&
                string.Equals(budgetEntity.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase))
            {
                await CarryForwardFromNowOnRuleToNextMonthAsync(userId, budgetEntity);
                budgetEntity.Scope = "this_month";
                budgetEntity.UpdatedAt = DateTime.UtcNow;
                await _budgetRepository.UpdateAsync(budgetEntity);
            }

            if (normalizedScope == "from_now_on" &&
                !string.Equals(budgetEntity.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase))
            {
                budgetEntity.Scope = "from_now_on";
                budgetEntity.UpdatedAt = DateTime.UtcNow;
                await _budgetRepository.UpdateAsync(budgetEntity);
            }

            await UpsertCategoryBudgetRowAsync(budgetEntity.Id, categoryId, budgetAmount);

            if (normalizedScope == "from_now_on")
            {
                var targetKey = MonthKey(targetYear, targetMonth);
                var futureBudgets = (await _budgetRepository.GetAllAsync(
                    filter: b => b.UserId == userId,
                    isTracking: false
                )) ?? new List<UserBudget>();

                foreach (var future in futureBudgets)
                {
                    if (MonthKey(future.Year, future.Month) > targetKey)
                    {
                        await UpsertCategoryBudgetRowAsync(future.Id, categoryId, budgetAmount);
                    }
                }
            }
        }

        private async Task UpsertCategoryBudgetRowAsync(int userBudgetId, int categoryId, decimal budgetAmount)
        {
            var categoryBudget = await _categoryBudgetRepository.GetAsync(
                filter: cb => cb.UserBudgetId == userBudgetId && cb.CategoryId == categoryId,
                isTracking: true
            );

            if (budgetAmount <= 0m)
            {
                if (categoryBudget != null)
                {
                    categoryBudget.BudgetAmount = 0m;
                    await _categoryBudgetRepository.UpdateAsync(categoryBudget);
                }
                return;
            }

            if (categoryBudget == null)
            {
                await _categoryBudgetRepository.CreateAsync(new CategoryBudget
                {
                    UserBudgetId = userBudgetId,
                    CategoryId = categoryId,
                    BudgetAmount = budgetAmount
                });
            }
            else
            {
                categoryBudget.BudgetAmount = budgetAmount;
                await _categoryBudgetRepository.UpdateAsync(categoryBudget);
            }
        }

        public async Task UpdateGroupBudgetAsync(
            string userId,
            string groupId,
            decimal budgetAmount,
            int? month = null,
            int? year = null,
            string scope = "this_month",
            int? tzOffsetMinutes = null)
        {
            if (budgetAmount < 0)
            {
                throw new ArgumentException("Group budget cannot be negative.");
            }
            if (_groupBudgetRepository == null || _categoryGroupRepository == null)
            {
                throw new InvalidOperationException("Group budgets are not configured.");
            }

            var group = await _categoryGroupRepository.GetAsync(
                filter: g => g.Id == groupId && g.UserId == userId,
                isTracking: false
            );
            if (group == null)
            {
                throw new KeyNotFoundException($"Category group {groupId} was not found.");
            }

            var (targetMonth, targetYear) = ResolveTargetMonthYear(month, year, tzOffsetMinutes);
            var normalizedScope = NormalizeScope(scope);

            var budgetEntity = await GetOrCreateUserBudgetForMonthAsync(
                userId,
                targetMonth,
                targetYear,
                normalizedScope);

            if (normalizedScope == "this_month" &&
                string.Equals(budgetEntity.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase))
            {
                await CarryForwardFromNowOnRuleToNextMonthAsync(userId, budgetEntity);
                budgetEntity.Scope = "this_month";
                budgetEntity.UpdatedAt = DateTime.UtcNow;
                await _budgetRepository.UpdateAsync(budgetEntity);
            }

            if (normalizedScope == "from_now_on" &&
                !string.Equals(budgetEntity.Scope, "from_now_on", StringComparison.OrdinalIgnoreCase))
            {
                budgetEntity.Scope = "from_now_on";
                budgetEntity.UpdatedAt = DateTime.UtcNow;
                await _budgetRepository.UpdateAsync(budgetEntity);
            }

            await UpsertGroupBudgetRowAsync(budgetEntity.Id, groupId, budgetAmount);

            if (normalizedScope == "from_now_on")
            {
                var targetKey = MonthKey(targetYear, targetMonth);
                var futureBudgets = (await _budgetRepository.GetAllAsync(
                    filter: b => b.UserId == userId,
                    isTracking: false
                )) ?? new List<UserBudget>();

                foreach (var future in futureBudgets)
                {
                    if (MonthKey(future.Year, future.Month) > targetKey)
                    {
                        await UpsertGroupBudgetRowAsync(future.Id, groupId, budgetAmount);
                    }
                }
            }
        }

        private async Task UpsertGroupBudgetRowAsync(int userBudgetId, string groupId, decimal budgetAmount)
        {
            if (_groupBudgetRepository == null) return;

            var existing = await _groupBudgetRepository.GetAsync(
                filter: gb => gb.UserBudgetId == userBudgetId && gb.GroupId == groupId,
                isTracking: true
            );

            if (budgetAmount <= 0m)
            {
                if (existing != null)
                {
                    existing.BudgetAmount = 0m;
                    await _groupBudgetRepository.UpdateAsync(existing);
                }
                return;
            }

            if (existing == null)
            {
                await _groupBudgetRepository.CreateAsync(new GroupBudget
                {
                    UserBudgetId = userBudgetId,
                    GroupId = groupId,
                    BudgetAmount = budgetAmount
                });
            }
            else
            {
                existing.BudgetAmount = budgetAmount;
                await _groupBudgetRepository.UpdateAsync(existing);
            }
        }

        public async Task<BillingCyclePreviewDto> GetBillingCyclePreviewAsync(
            string userId,
            int startDay = 1,
            int? tzOffsetMinutes = null)
        {
            var clampedDay = Math.Clamp(startDay, 1, 31);
            var localToday = DateTime.UtcNow.AddMinutes(tzOffsetMinutes ?? 0).Date;
            var (currentStart, currentEndExcl) = ComputeCycleBoundsLocal(localToday.Year, localToday.Month, clampedDay);
            var nextMonth = new DateTime(localToday.Year, localToday.Month, 1).AddMonths(1);
            var (nextStart, nextEndExcl) = ComputeCycleBoundsLocal(nextMonth.Year, nextMonth.Month, clampedDay);

            BudgetBillingCycleRule? pendingRule = null;
            if (_billingCycleRepository != null)
            {
                var rules = (await _billingCycleRepository.GetAllAsync(
                    filter: r => r.UserId == userId && r.EffectiveFromDate > localToday,
                    orderBy: q => q.OrderBy(r => r.EffectiveFromDate),
                    isTracking: false
                )) ?? new List<BudgetBillingCycleRule>();
                pendingRule = rules.LastOrDefault();
            }

            return new BillingCyclePreviewDto
            {
                StartDay = clampedDay,
                CurrentPeriodStart = currentStart,
                CurrentPeriodEnd = currentEndExcl.AddDays(-1),
                NextPeriodStart = nextStart,
                NextPeriodEnd = nextEndExcl.AddDays(-1),
                PendingStartDay = pendingRule?.StartDay,
                PendingEffectiveFrom = pendingRule?.EffectiveFromDate.Date
            };
        }

        public async Task<BillingCyclePreviewDto> UpdateBillingCycleAsync(
            string userId,
            int startDay,
            bool startNow,
            int? tzOffsetMinutes = null)
        {
            if (_billingCycleRepository == null)
            {
                throw new InvalidOperationException("Billing cycle repository is not configured.");
            }

            var clampedDay = Math.Clamp(startDay, 1, 31);
            var localToday = DateTime.UtcNow.AddMinutes(tzOffsetMinutes ?? 0).Date;
            var (currentStart, currentEndExcl) = ComputeCycleBoundsLocal(localToday.Year, localToday.Month, clampedDay);
            var nextMonth = new DateTime(localToday.Year, localToday.Month, 1).AddMonths(1);
            var (nextStart, _) = ComputeCycleBoundsLocal(nextMonth.Year, nextMonth.Month, clampedDay);

            var effectiveFrom = startNow ? currentStart.Date : nextStart.Date;

            // Remove any future pending rules that would be superseded
            var existingRules = (await _billingCycleRepository.GetAllAsync(
                filter: r => r.UserId == userId && r.EffectiveFromDate >= effectiveFrom,
                isTracking: true
            )) ?? new List<BudgetBillingCycleRule>();

            foreach (var r in existingRules)
            {
                await _billingCycleRepository.DeleteAsync(r);
            }

            await _billingCycleRepository.CreateAsync(new BudgetBillingCycleRule
            {
                UserId = userId,
                StartDay = clampedDay,
                EffectiveFromDate = effectiveFrom,
                AbsorbPrevious = startNow,
                CreatedAt = DateTime.UtcNow
            });

            return await GetBillingCyclePreviewAsync(userId, clampedDay, tzOffsetMinutes);
        }

        public async Task<UserBudget?> GetUserBudgetAsync(string userId, int month, int year)
        {
            return await _budgetRepository.GetAsync(
                filter: b => b.UserId == userId && b.Month == month && b.Year == year,
                isTracking: false
            );
        }
    }
}
