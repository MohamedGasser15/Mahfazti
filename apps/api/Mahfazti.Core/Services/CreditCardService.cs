using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.CreditCards;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class CreditCardService : ICreditCardService
    {
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<WalletTransaction> _txRepo;
        private readonly IRepository<CreditCardStatement> _statementRepo;
        private readonly IRepository<CreditCardInstallmentPlan> _planRepo;
        private readonly IRepository<CreditCardInstallmentItem> _itemRepo;
        private readonly IWalletService _walletService;
        private readonly IPreciousMetalsService? _metalsService;
        private readonly ICreditCardInstallmentReconciler _reconciler;
        private readonly ILogger<CreditCardService> _logger;

        public CreditCardService(
            IRepository<Account> accountRepo,
            IRepository<WalletTransaction> txRepo,
            IRepository<CreditCardStatement> statementRepo,
            IRepository<CreditCardInstallmentPlan> planRepo,
            IRepository<CreditCardInstallmentItem> itemRepo,
            IWalletService walletService,
            ILogger<CreditCardService> logger,
            IPreciousMetalsService? metalsService = null,
            ICreditCardInstallmentReconciler? reconciler = null)
        {
            _accountRepo = accountRepo;
            _txRepo = txRepo;
            _statementRepo = statementRepo;
            _planRepo = planRepo;
            _itemRepo = itemRepo;
            _walletService = walletService;
            _logger = logger;
            _metalsService = metalsService;
            _reconciler = reconciler ?? new CreditCardInstallmentReconciler(
                accountRepo, txRepo, statementRepo, planRepo, itemRepo);
        }

        private async Task<T> ExecuteInCardTransactionAsync<T>(Func<Task<T>> action)
        {
            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var result = await action();
                if (dbTx != null)
                {
                    await _accountRepo.CommitTransactionAsync();
                }
                return result;
            }
            catch
            {
                if (dbTx != null)
                {
                    await _accountRepo.RollbackTransactionAsync();
                }
                throw;
            }
            finally
            {
                if (dbTx != null)
                {
                    await dbTx.DisposeAsync();
                }
            }
        }

        private async Task ExecuteInCardTransactionAsync(Func<Task> action)
        {
            await ExecuteInCardTransactionAsync(async () =>
            {
                await action();
                return true;
            });
        }

        internal static bool IsLiquidPaymentAccount(Account account)
        {
            if (account.IsDeleted)
            {
                return false;
            }
            if (!string.IsNullOrWhiteSpace(account.Status) &&
                !account.Status.Equals("active", StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }
            if (!string.IsNullOrEmpty(account.PropertyCategory))
            {
                return false;
            }
            return string.Equals(account.Type, "cash", StringComparison.OrdinalIgnoreCase) ||
                   string.Equals(account.Type, "bank", StringComparison.OrdinalIgnoreCase) ||
                   string.Equals(account.Type, "ewallet", StringComparison.OrdinalIgnoreCase);
        }

        private async Task<Account> GetCreditCardAsync(string userId, int accountId, bool isTracking = false)
        {
            var card = await _accountRepo.GetAsync(
                a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: isTracking);

            if (card == null)
                throw new KeyNotFoundException("Credit card account was not found.");

            if (!string.Equals(card.Type, "credit_card", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Selected account is not a credit card.");

            return card;
        }

        private static DateTime ResolveCurrentCycleEnd(Account card, CreditCardStatement? latestStatement, DateTime nowUtc)
        {
            if (latestStatement != null && latestStatement.ClosingDate >= nowUtc)
            {
                return latestStatement.ClosingDate;
            }

            if (latestStatement != null && latestStatement.ClosingDate < nowUtc)
            {
                var nextFromLatest = latestStatement.ClosingDate.AddMonths(1);
                while (nextFromLatest < nowUtc)
                {
                    nextFromLatest = nextFromLatest.AddMonths(1);
                }
                return nextFromLatest;
            }

            var billingDay = Math.Clamp(card.BillingDay ?? 1, 1, 28);
            var candidate = new DateTime(nowUtc.Year, nowUtc.Month, billingDay, 23, 59, 59, DateTimeKind.Utc);
            if (candidate < nowUtc)
            {
                candidate = candidate.AddMonths(1);
            }
            return candidate;
        }

        private static decimal ResolveRepaymentInCardCurrency(WalletTransaction tx, string cardCurrency)
        {
            if (tx.DestinationAmount.HasValue && tx.DestinationAmount.Value > 0m)
            {
                return tx.DestinationAmount.Value;
            }
            if (string.Equals(tx.Currency, cardCurrency, StringComparison.OrdinalIgnoreCase) || tx.ExchangeRate <= 0m)
            {
                return tx.Amount;
            }
            return Math.Round(tx.Amount / tx.ExchangeRate, 2);
        }

        private static List<WalletTransaction> GetCardRepaymentsOrdered(int cardId, List<WalletTransaction> cardTxs)
        {
            return cardTxs
                .Where(t => !t.IsDeleted &&
                            (t.Tags == null || !t.Tags.Contains("balance_adjustment", StringComparison.OrdinalIgnoreCase)) &&
                            ((string.Equals(t.Type, "Transfer", StringComparison.OrdinalIgnoreCase) && t.ToAccountId == cardId) ||
                             (string.Equals(t.Type, "Income", StringComparison.OrdinalIgnoreCase) && t.AccountId == cardId) ||
                             (string.Equals(t.Type, "Deposit", StringComparison.OrdinalIgnoreCase) && t.AccountId == cardId)))
                .OrderBy(t => t.TransactionDate)
                .ThenBy(t => t.Id)
                .ToList();
        }

        private static int? ParseTaggedId(string? tags, string prefix)
        {
            if (string.IsNullOrWhiteSpace(tags)) return null;
            foreach (var part in tags.Split(';', StringSplitOptions.RemoveEmptyEntries))
            {
                if (part.StartsWith(prefix, StringComparison.OrdinalIgnoreCase) &&
                    int.TryParse(part.Substring(prefix.Length), out var parsed))
                {
                    return parsed;
                }
            }
            return null;
        }

        private static List<CreditCardStatementDto> ComputeStatementDtos(
            Account card,
            List<CreditCardStatement> statements,
            List<WalletTransaction> cardTxs,
            out HashSet<int> consumedByStatements)
        {
            var orderedAsc = statements
                .Where(s => !s.IsDeleted)
                .OrderBy(s => s.ClosingDate)
                .ToList();

            var repayments = GetCardRepaymentsOrdered(card.Id, cardTxs);
            consumedByStatements = new HashSet<int>();
            var dtos = new List<CreditCardStatementDto>();
            var now = DateTime.UtcNow;

            for (int i = 0; i < orderedAsc.Count; i++)
            {
                var stmt = orderedAsc[i];
                var nextClosing = i + 1 < orderedAsc.Count
                    ? orderedAsc[i + 1].ClosingDate
                    : DateTime.MaxValue;

                decimal paid = stmt.IsMarkedPaid ? stmt.StatementAmount : 0m;
                foreach (var r in repayments)
                {
                    if (stmt.IsMarkedPaid) break;
                    if (consumedByStatements.Contains(r.Id)) continue;
                    if (ParseTaggedId(r.Tags, "inst:") != null) continue;

                    var explicitStmtId = ParseTaggedId(r.Tags, "stmt:");
                    bool explicitlyLinked = explicitStmtId == stmt.Id;
                    bool inWindow = explicitStmtId == null &&
                        r.TransactionDate >= stmt.CycleStartDate &&
                        r.TransactionDate <= nextClosing;

                    if (explicitlyLinked || inWindow)
                    {
                        paid += ResolveRepaymentInCardCurrency(r, card.Currency);
                        consumedByStatements.Add(r.Id);
                    }
                }

                var cappedPaid = Math.Min(stmt.StatementAmount, paid);
                var remaining = Math.Max(0m, stmt.StatementAmount - cappedPaid);
                string status;
                if (stmt.StatementAmount <= 0m || remaining == 0m)
                {
                    status = "paid_in_full";
                }
                else if (cappedPaid > 0m)
                {
                    status = "partially_paid";
                }
                else if (now > stmt.DueDate)
                {
                    status = "overdue";
                }
                else
                {
                    status = "unpaid";
                }

                dtos.Add(new CreditCardStatementDto
                {
                    Id = stmt.Id,
                    AccountId = stmt.AccountId,
                    CycleStartDate = stmt.CycleStartDate,
                    ClosingDate = stmt.ClosingDate,
                    DueDate = stmt.DueDate,
                    StatementAmount = stmt.StatementAmount,
                    PaidAmount = cappedPaid,
                    RemainingAmount = remaining,
                    Status = status,
                    Note = stmt.Note
                });
            }

            return dtos.OrderByDescending(d => d.ClosingDate).ToList();
        }

        /// <summary>
        /// Allocates repayments to installment items deterministically without double-deducting debt:
        /// 1. Repayments tagged with inst:{itemId} allocate directly to that item.
        /// 2. Excess/unallocated repayments (not already consumed by statement bills) allocate FIFO by DueDate ASC.
        /// Passing DueDate alone never marks an installment paid.
        /// </summary>
        private async Task<Dictionary<int, (decimal Paid, decimal Remaining)>> SyncInstallmentAllocationsAsync(
            Account card,
            List<CreditCardStatement> statements,
            List<CreditCardInstallmentItem> items,
            List<WalletTransaction> cardTxs)
        {
            var result = new Dictionary<int, (decimal Paid, decimal Remaining)>();
            if (items.Count == 0) return result;

            var repayments = GetCardRepaymentsOrdered(card.Id, cardTxs);
            var allocatedByItem = items.ToDictionary(i => i.Id, _ => 0m);
            var paidDateByItem = new Dictionary<int, DateTime?>();

            var usedTxIds = new HashSet<int>();

            // 1. Direct installment-tagged repayments
            foreach (var r in repayments)
            {
                var instId = ParseTaggedId(r.Tags, "inst:");
                if (instId.HasValue && allocatedByItem.ContainsKey(instId.Value))
                {
                    var amount = ResolveRepaymentInCardCurrency(r, card.Currency);
                    allocatedByItem[instId.Value] += amount;
                    paidDateByItem[instId.Value] = r.TransactionDate;
                    usedTxIds.Add(r.Id);
                }
            }

            // 2. Untagged repayments: after covering statement bills, excess allocates FIFO across remaining installments
            var statementDtos = ComputeStatementDtos(card, statements, cardTxs, out _);
            var totalStatementDue = statementDtos.Sum(s => s.StatementAmount);
            var untaggedPool = repayments
                .Where(r => !usedTxIds.Contains(r.Id) && ParseTaggedId(r.Tags, "inst:") == null)
                .ToList();

            decimal untaggedSum = untaggedPool.Sum(r => ResolveRepaymentInCardCurrency(r, card.Currency));
            decimal availableForInstallments = Math.Max(0m, untaggedSum - totalStatementDue);
            DateTime? latestUntaggedDate = untaggedPool.LastOrDefault()?.TransactionDate;

            var orderedItems = items
                .OrderBy(i => i.DueDate)
                .ThenBy(i => i.InstallmentNumber)
                .ThenBy(i => i.Id)
                .ToList();

            foreach (var item in orderedItems)
            {
                var alreadyDirect = allocatedByItem[item.Id];
                var needed = Math.Max(0m, item.Amount - alreadyDirect);
                if (needed > 0m && availableForInstallments > 0m)
                {
                    var apply = Math.Min(needed, availableForInstallments);
                    allocatedByItem[item.Id] += apply;
                    availableForInstallments -= apply;
                    if (latestUntaggedDate.HasValue)
                    {
                        paidDateByItem[item.Id] = latestUntaggedDate;
                    }
                }

                var paid = Math.Min(item.Amount, allocatedByItem[item.Id]);
                var remaining = Math.Max(0m, item.Amount - paid);
                result[item.Id] = (paid, remaining);

                var nextStatus = remaining == 0m && item.Amount > 0m ? "paid" : "upcoming";
                DateTime? nextPaidDate = nextStatus == "paid"
                    ? (paidDateByItem.TryGetValue(item.Id, out var dt) ? dt : DateTime.UtcNow)
                    : null;

                if (!string.Equals(item.Status, nextStatus, StringComparison.OrdinalIgnoreCase) ||
                    item.PaidDate != nextPaidDate)
                {
                    item.Status = nextStatus;
                    item.PaidDate = nextPaidDate;
                    await _itemRepo.UpdateAsync(item);
                }
            }

            await _itemRepo.SaveAsync();
            return result;
        }

        public async Task<CreditCardDetailsDto> GetCreditCardDetailsAsync(string userId, int accountId)
        {
            var card = await GetCreditCardAsync(userId, accountId, isTracking: false);
            var statements = (await _statementRepo.GetAllAsync(
                s => s.AccountId == accountId && s.UserId == userId && !s.IsDeleted,
                isTracking: false)) ?? new List<CreditCardStatement>();

            var plans = (await _planRepo.GetAllAsync(
                p => p.AccountId == accountId && p.UserId == userId && !p.IsDeleted,
                isTracking: false)) ?? new List<CreditCardInstallmentPlan>();

            var planIds = plans.Select(p => p.Id).ToHashSet();
            var items = planIds.Count == 0
                ? new List<CreditCardInstallmentItem>()
                : ((await _itemRepo.GetAllAsync(
                    i => planIds.Contains(i.PlanId) && !i.IsDeleted,
                    isTracking: false)) ?? new List<CreditCardInstallmentItem>());

            var cardTxs = (await _txRepo.GetAllAsync(
                t => t.UserId == userId && !t.IsDeleted && (t.AccountId == accountId || t.ToAccountId == accountId),
                isTracking: false)) ?? new List<WalletTransaction>();

            // Pure read-only computation: never writes to DB during GET
            var allocation = _reconciler.ComputeAllocation(card, statements, items, cardTxs);
            var statementDtos = allocation.Statements;
            var currentStatement = statementDtos.FirstOrDefault();

            var now = DateTime.UtcNow;
            var cycleEnd = ResolveCurrentCycleEnd(card, statements.OrderByDescending(s => s.ClosingDate).FirstOrDefault(), now);
            var cycleStart = currentStatement?.ClosingDate ?? cycleEnd.AddMonths(-1);

            var currentCyclePurchases = cardTxs
                .Where(t => t.AccountId == accountId &&
                            (t.Tags == null || !t.Tags.Contains("balance_adjustment", StringComparison.OrdinalIgnoreCase)) &&
                            (string.Equals(t.Type, "Expense", StringComparison.OrdinalIgnoreCase) ||
                             string.Equals(t.Type, "Withdrawal", StringComparison.OrdinalIgnoreCase)) &&
                            t.TransactionDate >= cycleStart &&
                            t.TransactionDate <= cycleEnd)
                .Sum(t => t.Amount + t.TransferFee);

            var planDtos = new List<CreditCardInstallmentPlanDto>();
            var upcomingItems = new List<CreditCardUpcomingItemDto>();

            decimal dueFromInstallments = 0m;
            decimal futureInstallmentsTotal = 0m;

            foreach (var plan in plans.OrderByDescending(p => p.CreatedAt))
            {
                var planItems = items
                    .Where(i => i.PlanId == plan.Id)
                    .OrderBy(i => i.InstallmentNumber)
                    .ToList();

                (decimal Paid, decimal Remaining, string Status, DateTime? PaidDate, int? StatementId) stateFor(CreditCardInstallmentItem i) =>
                    allocation.ItemStates.TryGetValue(i.Id, out var s)
                        ? s
                        : (0m, i.Amount, i.Status, i.PaidDate, i.StatementId);

                var unpaidItems = planItems.Where(i => stateFor(i).Status != "paid").ToList();
                var dueThisCycle = unpaidItems.Where(i => i.DueDate <= cycleEnd).Sum(i => stateFor(i).Remaining);
                var futureSum = unpaidItems.Where(i => i.DueDate > cycleEnd).Sum(i => stateFor(i).Remaining);

                dueFromInstallments += dueThisCycle;
                futureInstallmentsTotal += futureSum;

                planDtos.Add(new CreditCardInstallmentPlanDto
                {
                    Id = plan.Id,
                    AccountId = plan.AccountId,
                    Title = plan.Title,
                    TotalAmount = plan.TotalAmount,
                    InstallmentCount = plan.InstallmentCount,
                    MonthlyAmount = plan.MonthlyAmount,
                    InterestAmount = plan.InterestAmount,
                    PurchaseDate = plan.PurchaseDate,
                    StartDate = plan.StartDate,
                    Mode = plan.Mode,
                    LinkedPurchaseTransactionId = plan.LinkedPurchaseTransactionId,
                    Note = plan.Note,
                    RemainingAmount = unpaidItems.Sum(i => stateFor(i).Remaining),
                    RemainingCount = unpaidItems.Count,
                    Items = planItems.Select(i =>
                    {
                        var st = stateFor(i);
                        return new CreditCardInstallmentItemDto
                        {
                            Id = i.Id,
                            PlanId = i.PlanId,
                            InstallmentNumber = i.InstallmentNumber,
                            DueDate = i.DueDate,
                            Amount = i.Amount,
                            PaidAmount = st.Paid,
                            RemainingAmount = st.Remaining,
                            Status = st.Status,
                            PaidDate = st.PaidDate
                        };
                    }).ToList()
                });

                // Only surface an installment in Upcoming if it is NOT already billed inside an unpaid currentStatement
                var nextUnbilled = unpaidItems.FirstOrDefault(i =>
                    currentStatement == null ||
                    currentStatement.RemainingAmount <= 0m ||
                    stateFor(i).StatementId != currentStatement.Id);
                if (nextUnbilled != null)
                {
                    upcomingItems.Add(new CreditCardUpcomingItemDto
                    {
                        Kind = "installment_due",
                        AccountId = card.Id,
                        AccountName = card.Name,
                        Currency = card.Currency,
                        Title = $"{plan.Title} ({nextUnbilled.InstallmentNumber}/{plan.InstallmentCount})",
                        Amount = stateFor(nextUnbilled).Remaining,
                        DueDate = nextUnbilled.DueDate,
                        ReferenceId = nextUnbilled.Id
                    });
                }
            }

            if (currentStatement != null && currentStatement.RemainingAmount > 0m)
            {
                upcomingItems.Add(new CreditCardUpcomingItemDto
                {
                    Kind = "statement_due",
                    AccountId = card.Id,
                    AccountName = card.Name,
                    Currency = card.Currency,
                    Title = $"{card.Name} statement bill",
                    Amount = currentStatement.RemainingAmount,
                    DueDate = currentStatement.DueDate,
                    ReferenceId = currentStatement.Id
                });
            }

            upcomingItems = upcomingItems.OrderBy(u => u.DueDate).ToList();

            var creditLimit = card.CreditLimit ?? 0m;
            var availableCredit = Math.Max(0m, creditLimit - card.Balance);
            var nextStatementDue = currentStatement != null && currentStatement.RemainingAmount > 0m
                ? currentStatement
                : null;

            string? defaultPaymentAccountName = null;
            string? defaultPaymentAccountCurrency = null;
            bool defaultPaymentAccountValid = false;
            if (card.DefaultPaymentAccountId.HasValue)
            {
                var defaultAccount = await _accountRepo.GetAsync(
                    a => a.Id == card.DefaultPaymentAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: false);
                if (defaultAccount != null && IsLiquidPaymentAccount(defaultAccount))
                {
                    defaultPaymentAccountName = defaultAccount.Name;
                    defaultPaymentAccountCurrency = defaultAccount.Currency;
                    defaultPaymentAccountValid = true;
                }
            }

            return new CreditCardDetailsDto
            {
                AccountId = card.Id,
                Name = card.Name,
                Currency = card.Currency,
                CreditLimit = creditLimit,
                TotalYouOwe = card.Balance,
                AvailableCredit = availableCredit,
                CreditUsed = card.Balance,
                CreditBalanceConfirmed = card.CreditBalanceConfirmed,
                BillingDay = card.BillingDay,
                DueDay = card.DueDay,
                MinPaymentPercentage = card.MinPaymentPercentage,
                DefaultPaymentAccountId = card.DefaultPaymentAccountId,
                DefaultPaymentAccountName = defaultPaymentAccountName,
                DefaultPaymentAccountCurrency = defaultPaymentAccountCurrency,
                DefaultPaymentAccountValid = defaultPaymentAccountValid,
                CurrentStatement = currentStatement,
                Statements = statementDtos,
                CurrentCyclePurchases = currentCyclePurchases,
                DueFromInstallments = dueFromInstallments,
                FutureInstallmentsTotal = futureInstallmentsTotal,
                NextPaymentDueDate = nextStatementDue?.DueDate ?? upcomingItems.FirstOrDefault()?.DueDate,
                NextPaymentDueAmount = nextStatementDue?.RemainingAmount ?? upcomingItems.FirstOrDefault()?.Amount ?? 0m,
                InstallmentPlans = planDtos,
                UpcomingItems = upcomingItems
            };
        }

        public async Task<CreditCardStatementDto> AddStatementBillAsync(string userId, int accountId, AddCreditCardStatementDto dto)
        {
            if (dto.StatementAmount < 0m)
                throw new ArgumentException("Statement amount cannot be negative.");
            if (dto.DueDate < dto.ClosingDate)
                throw new ArgumentException("Due date cannot be earlier than closing date.");

            return await ExecuteInCardTransactionAsync(async () =>
            {
                var card = await GetCreditCardAsync(userId, accountId, isTracking: false);

                var cycleStart = dto.CycleStartDate ?? dto.ClosingDate.AddMonths(-1);
                var statement = new CreditCardStatement
                {
                    UserId = userId,
                    AccountId = accountId,
                    CycleStartDate = cycleStart,
                    ClosingDate = dto.ClosingDate,
                    DueDate = dto.DueDate,
                    StatementAmount = dto.StatementAmount,
                    IsMarkedPaid = dto.IsPaid,
                    Note = dto.Note,
                    CreatedAt = DateTime.UtcNow
                };

                await _statementRepo.CreateAsync(statement);
                await _statementRepo.SaveAsync();
                await _reconciler.ReconcileAsync(userId, accountId);

                var allStatements = (await _statementRepo.GetAllAsync(
                    s => s.AccountId == accountId && s.UserId == userId && !s.IsDeleted,
                    isTracking: false)) ?? new List<CreditCardStatement>();

                var cardTxs = (await _txRepo.GetAllAsync(
                    t => t.UserId == userId && !t.IsDeleted && (t.AccountId == accountId || t.ToAccountId == accountId),
                    isTracking: false)) ?? new List<WalletTransaction>();

                return _reconciler.ComputeAllocation(card, allStatements, new List<CreditCardInstallmentItem>(), cardTxs)
                    .Statements
                    .First(s => s.Id == statement.Id);
            });
        }

        private static List<CreditCardInstallmentItem> BuildInstallmentItems(
            int planId,
            decimal totalWithInterest,
            int count,
            DateTime startDate)
        {
            var items = new List<CreditCardInstallmentItem>(count);
            var baseMonthly = Math.Round(totalWithInterest / count, 2, MidpointRounding.AwayFromZero);
            decimal allocated = 0m;

            for (int i = 1; i <= count; i++)
            {
                var amount = i < count ? baseMonthly : Math.Round(totalWithInterest - allocated, 2);
                allocated += amount;

                items.Add(new CreditCardInstallmentItem
                {
                    PlanId = planId,
                    InstallmentNumber = i,
                    DueDate = startDate.AddMonths(i - 1),
                    Amount = amount,
                    Status = "upcoming"
                });
            }

            return items;
        }

        private async Task ValidateAlreadyIncludedCapAsync(
            string userId,
            Account card,
            decimal newObligation,
            int? excludePlanId = null)
        {
            var existingPlans = (await _planRepo.GetAllAsync(
                p => p.AccountId == card.Id &&
                     p.UserId == userId &&
                     !p.IsDeleted &&
                     p.Mode == "already_included" &&
                     (!excludePlanId.HasValue || p.Id != excludePlanId.Value),
                isTracking: false)) ?? new List<CreditCardInstallmentPlan>();

            var existingIds = existingPlans.Select(p => p.Id).ToHashSet();
            decimal existingRemaining = 0m;
            if (existingIds.Count > 0)
            {
                var existingItems = (await _itemRepo.GetAllAsync(
                    i => existingIds.Contains(i.PlanId) &&
                         !i.IsDeleted &&
                         i.Status != "paid",
                    isTracking: false)) ?? new List<CreditCardInstallmentItem>();
                existingRemaining = existingItems.Sum(i => i.Amount);
            }

            if (existingRemaining + newObligation > card.Balance)
            {
                throw new InvalidOperationException(
                    $"Total already-included installment obligations ({existingRemaining + newObligation:0.##} {card.Currency}) exceed current card debt ({card.Balance:0.##} {card.Currency}).");
            }
        }

        public async Task<CreditCardInstallmentPlanDto> TrackInstallmentAsync(string userId, int accountId, TrackInstallmentDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.Title))
                throw new ArgumentException("Installment title is required.");
            if (dto.TotalAmount <= 0m)
                throw new ArgumentException("Installment total amount must be greater than zero.");
            if (dto.InstallmentCount < 1)
                throw new ArgumentException("Installment count must be at least 1.");
            if (dto.InterestAmount < 0m)
                throw new ArgumentException("Interest amount cannot be negative.");

            var mode = dto.Mode?.Trim().ToLowerInvariant() ?? "already_included";
            if (mode is not ("already_included" or "add_purchase"))
                throw new ArgumentException("Installment mode must be 'already_included' or 'add_purchase'.");

            return await ExecuteInCardTransactionAsync(async () =>
            {
                var card = await GetCreditCardAsync(userId, accountId, isTracking: false);
                var totalWithInterest = dto.TotalAmount + dto.InterestAmount;

                if (mode == "already_included")
                {
                    await ValidateAlreadyIncludedCapAsync(userId, card, totalWithInterest);
                }

                int? linkedTxId = null;
                if (mode == "add_purchase")
                {
                    // Single accounting rule: full obligation (principal + interest) enters debt & spent once at purchase
                    var purchaseTx = await _walletService.AddTransactionAsync(userId, new AddTransactionDto
                    {
                        AccountId = accountId,
                        Title = dto.Title.Trim(),
                        Description = dto.Note,
                        Amount = totalWithInterest,
                        Type = "Expense",
                        Currency = card.Currency,
                        CategoryId = dto.CategoryId,
                        Tags = "cc_installment_purchase",
                        TransactionDate = dto.PurchaseDate ?? DateTime.UtcNow
                    });
                    linkedTxId = purchaseTx.Id;
                }

                var monthlyAmount = Math.Round(totalWithInterest / dto.InstallmentCount, 2, MidpointRounding.AwayFromZero);

                var plan = new CreditCardInstallmentPlan
                {
                    UserId = userId,
                    AccountId = accountId,
                    Title = dto.Title.Trim(),
                    TotalAmount = dto.TotalAmount,
                    InstallmentCount = dto.InstallmentCount,
                    MonthlyAmount = monthlyAmount,
                    InterestAmount = dto.InterestAmount,
                    PurchaseDate = dto.PurchaseDate ?? DateTime.UtcNow,
                    StartDate = dto.StartDate,
                    Mode = mode,
                    LinkedPurchaseTransactionId = linkedTxId,
                    CategoryId = dto.CategoryId,
                    Note = dto.Note,
                    CreatedAt = DateTime.UtcNow
                };

                await _planRepo.CreateAsync(plan);
                await _planRepo.SaveAsync();

                var items = BuildInstallmentItems(plan.Id, totalWithInterest, dto.InstallmentCount, dto.StartDate);
                foreach (var item in items)
                {
                    await _itemRepo.CreateAsync(item);
                }
                await _itemRepo.SaveAsync();
                await _reconciler.ReconcileAsync(userId, accountId);

                return new CreditCardInstallmentPlanDto
                {
                    Id = plan.Id,
                    AccountId = plan.AccountId,
                    Title = plan.Title,
                    TotalAmount = plan.TotalAmount,
                    InstallmentCount = plan.InstallmentCount,
                    MonthlyAmount = plan.MonthlyAmount,
                    InterestAmount = plan.InterestAmount,
                    PurchaseDate = plan.PurchaseDate,
                    StartDate = plan.StartDate,
                    Mode = plan.Mode,
                    LinkedPurchaseTransactionId = plan.LinkedPurchaseTransactionId,
                    Note = plan.Note,
                    RemainingAmount = items.Sum(i => i.Amount),
                    RemainingCount = items.Count,
                    Items = items.Select(i => new CreditCardInstallmentItemDto
                    {
                        Id = i.Id,
                        PlanId = i.PlanId,
                        InstallmentNumber = i.InstallmentNumber,
                        DueDate = i.DueDate,
                        Amount = i.Amount,
                        PaidAmount = 0m,
                        RemainingAmount = i.Amount,
                        Status = i.Status,
                        PaidDate = i.PaidDate
                    }).ToList()
                };
            });
        }

        public async Task<CreditCardInstallmentPlanDto> UpdateInstallmentAsync(string userId, int accountId, int planId, UpdateInstallmentDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.Title))
                throw new ArgumentException("Installment title is required.");
            if (dto.TotalAmount <= 0m)
                throw new ArgumentException("Installment total amount must be greater than zero.");
            if (dto.InstallmentCount < 1)
                throw new ArgumentException("Installment count must be at least 1.");
            if (dto.InterestAmount < 0m)
                throw new ArgumentException("Interest amount cannot be negative.");

            return await ExecuteInCardTransactionAsync(async () =>
            {
                var card = await GetCreditCardAsync(userId, accountId, isTracking: false);
                var plan = await _planRepo.GetAsync(
                    p => p.Id == planId && p.AccountId == accountId && p.UserId == userId && !p.IsDeleted,
                    isTracking: true);

                if (plan == null)
                    throw new KeyNotFoundException("Installment plan was not found.");

                var existingItems = (await _itemRepo.GetAllAsync(
                    i => i.PlanId == planId && !i.IsDeleted,
                    isTracking: true)) ?? new List<CreditCardInstallmentItem>();

                var paidItems = existingItems
                    .Where(i => string.Equals(i.Status, "paid", StringComparison.OrdinalIgnoreCase))
                    .OrderBy(i => i.InstallmentNumber)
                    .ToList();

                var paidTotal = paidItems.Sum(i => i.Amount);
                var newTotalWithInterest = dto.TotalAmount + dto.InterestAmount;

                if (newTotalWithInterest < paidTotal || dto.InstallmentCount < paidItems.Count)
                {
                    throw new InvalidOperationException("Cannot reduce installment plan below already-paid installments.");
                }

                if (string.Equals(plan.Mode, "already_included", StringComparison.OrdinalIgnoreCase))
                {
                    await ValidateAlreadyIncludedCapAsync(userId, card, newTotalWithInterest - paidTotal, excludePlanId: plan.Id);
                }

                if (string.Equals(plan.Mode, "add_purchase", StringComparison.OrdinalIgnoreCase) &&
                    plan.LinkedPurchaseTransactionId.HasValue)
                {
                    await _walletService.UpdateTransactionAsync(plan.LinkedPurchaseTransactionId.Value, userId, new UpdateTransactionDto
                    {
                        AccountId = accountId,
                        Title = dto.Title.Trim(),
                        Description = dto.Note,
                        Amount = newTotalWithInterest,
                        Type = "Expense",
                        Currency = card.Currency,
                        CategoryId = plan.CategoryId,
                        Tags = "cc_installment_purchase",
                        TransactionDate = plan.PurchaseDate
                    });
                }

                plan.Title = dto.Title.Trim();
                plan.TotalAmount = dto.TotalAmount;
                plan.InstallmentCount = dto.InstallmentCount;
                plan.InterestAmount = dto.InterestAmount;
                plan.MonthlyAmount = Math.Round(newTotalWithInterest / dto.InstallmentCount, 2, MidpointRounding.AwayFromZero);
                plan.StartDate = dto.StartDate;
                plan.Note = dto.Note;
                plan.UpdatedAt = DateTime.UtcNow;

                await _planRepo.UpdateAsync(plan);

                foreach (var unpaid in existingItems.Where(i => !string.Equals(i.Status, "paid", StringComparison.OrdinalIgnoreCase)))
                {
                    unpaid.IsDeleted = true;
                    await _itemRepo.UpdateAsync(unpaid);
                }

                var remainingCount = dto.InstallmentCount - paidItems.Count;
                var remainingTotal = newTotalWithInterest - paidTotal;
                var rebuiltUnpaid = new List<CreditCardInstallmentItem>();
                if (remainingCount > 0)
                {
                    var nextStart = dto.StartDate.AddMonths(paidItems.Count);
                    rebuiltUnpaid = BuildInstallmentItems(plan.Id, remainingTotal, remainingCount, nextStart);
                    for (int idx = 0; idx < rebuiltUnpaid.Count; idx++)
                    {
                        rebuiltUnpaid[idx].InstallmentNumber = paidItems.Count + idx + 1;
                        await _itemRepo.CreateAsync(rebuiltUnpaid[idx]);
                    }
                }

                await _itemRepo.SaveAsync();
                await _reconciler.ReconcileAsync(userId, accountId);

                var allCurrent = paidItems.Concat(rebuiltUnpaid).OrderBy(i => i.InstallmentNumber).ToList();
                return new CreditCardInstallmentPlanDto
                {
                    Id = plan.Id,
                    AccountId = plan.AccountId,
                    Title = plan.Title,
                    TotalAmount = plan.TotalAmount,
                    InstallmentCount = plan.InstallmentCount,
                    MonthlyAmount = plan.MonthlyAmount,
                    InterestAmount = plan.InterestAmount,
                    PurchaseDate = plan.PurchaseDate,
                    StartDate = plan.StartDate,
                    Mode = plan.Mode,
                    LinkedPurchaseTransactionId = plan.LinkedPurchaseTransactionId,
                    Note = plan.Note,
                    RemainingAmount = rebuiltUnpaid.Sum(i => i.Amount),
                    RemainingCount = rebuiltUnpaid.Count,
                    Items = allCurrent.Select(i => new CreditCardInstallmentItemDto
                    {
                        Id = i.Id,
                        PlanId = i.PlanId,
                        InstallmentNumber = i.InstallmentNumber,
                        DueDate = i.DueDate,
                        Amount = i.Amount,
                        PaidAmount = string.Equals(i.Status, "paid", StringComparison.OrdinalIgnoreCase) ? i.Amount : 0m,
                        RemainingAmount = string.Equals(i.Status, "paid", StringComparison.OrdinalIgnoreCase) ? 0m : i.Amount,
                        Status = i.Status,
                        PaidDate = i.PaidDate
                    }).ToList()
                };
            });
        }

        public async Task<bool> DeleteInstallmentAsync(string userId, int accountId, int planId)
        {
            return await ExecuteInCardTransactionAsync(async () =>
            {
                await GetCreditCardAsync(userId, accountId, isTracking: false);
                var plan = await _planRepo.GetAsync(
                    p => p.Id == planId && p.AccountId == accountId && p.UserId == userId && !p.IsDeleted,
                    isTracking: true);

                if (plan == null) return false;

                var items = (await _itemRepo.GetAllAsync(
                    i => i.PlanId == planId && !i.IsDeleted,
                    isTracking: true)) ?? new List<CreditCardInstallmentItem>();

                if (items.Any(i => string.Equals(i.Status, "paid", StringComparison.OrdinalIgnoreCase)))
                {
                    throw new InvalidOperationException("Cannot delete an installment plan that already has paid installments.");
                }

                if (string.Equals(plan.Mode, "add_purchase", StringComparison.OrdinalIgnoreCase) &&
                    plan.LinkedPurchaseTransactionId.HasValue)
                {
                    await _walletService.DeleteTransactionAsync(plan.LinkedPurchaseTransactionId.Value, userId);
                }

                plan.IsDeleted = true;
                plan.UpdatedAt = DateTime.UtcNow;
                await _planRepo.UpdateAsync(plan);

                foreach (var item in items)
                {
                    item.IsDeleted = true;
                    await _itemRepo.UpdateAsync(item);
                }

                await _planRepo.SaveAsync();
                return true;
            });
        }

        public async Task<PayCreditCardResultDto> PayCardAsync(string userId, int accountId, PayCreditCardDto dto)
        {
            if (dto.AmountInCardCurrency <= 0m)
                throw new ArgumentException("Payment amount must be greater than zero.");

            return await ExecuteInCardTransactionAsync(async () =>
            {
                var card = await GetCreditCardAsync(userId, accountId, isTracking: false);
                if (dto.AmountInCardCurrency > card.Balance)
                {
                    throw new InvalidOperationException(
                        $"Credit card repayment exceeds current debt ({card.Balance:0.##} {card.Currency}).");
                }

                int effectiveFromAccountId = dto.FromAccountId;
                if (effectiveFromAccountId <= 0)
                {
                    if (!card.DefaultPaymentAccountId.HasValue)
                        throw new ArgumentException("Source payment account is required.");

                    effectiveFromAccountId = card.DefaultPaymentAccountId.Value;
                }

                var fromAccount = await _accountRepo.GetAsync(
                    a => a.Id == effectiveFromAccountId && a.UserId == userId && !a.IsDeleted,
                    isTracking: false);

                if (fromAccount == null)
                {
                    throw new KeyNotFoundException(
                        dto.FromAccountId <= 0
                            ? "Your default payment account was deleted or is no longer available. Please choose another payment account."
                            : "Source payment account was not found.");
                }
                if (!IsLiquidPaymentAccount(fromAccount))
                {
                    throw new InvalidOperationException(
                        dto.FromAccountId <= 0
                            ? "Your default payment account is no longer valid for credit card payments. Please choose another payment account."
                            : "Source payment account must be a liquid financial account (cash, bank, or e-wallet).");
                }

                if (dto.StatementId.HasValue)
                {
                    var stmt = await _statementRepo.GetAsync(
                        s => s.Id == dto.StatementId.Value && s.AccountId == accountId && s.UserId == userId && !s.IsDeleted,
                        isTracking: false);
                    if (stmt == null)
                        throw new KeyNotFoundException("Statement bill was not found for this credit card.");
                }

                if (dto.InstallmentItemId.HasValue)
                {
                    var cardPlans = (await _planRepo.GetAllAsync(
                        p => p.AccountId == accountId && p.UserId == userId && !p.IsDeleted,
                        isTracking: false)) ?? new List<CreditCardInstallmentPlan>();
                    var cardPlanIds = cardPlans.Select(p => p.Id).ToHashSet();
                    var item = await _itemRepo.GetAsync(
                        i => i.Id == dto.InstallmentItemId.Value && cardPlanIds.Contains(i.PlanId) && !i.IsDeleted,
                        isTracking: false);
                    if (item == null)
                        throw new KeyNotFoundException("Installment item was not found for this credit card.");
                }

                decimal rate = 1.0m;
                if (!string.Equals(fromAccount.Currency, card.Currency, StringComparison.OrdinalIgnoreCase))
                {
                    if (dto.ExchangeRate.HasValue && dto.ExchangeRate.Value > 0m)
                    {
                        rate = dto.ExchangeRate.Value;
                    }
                    else if (_metalsService != null)
                    {
                        var fetched = await _metalsService.GetExchangeRateAsync(card.Currency, fromAccount.Currency);
                        if (fetched.HasValue && fetched.Value > 0m)
                        {
                            rate = fetched.Value;
                        }
                        else
                        {
                            throw new InvalidOperationException(
                                $"Exchange rate from {card.Currency} to {fromAccount.Currency} is unavailable.");
                        }
                    }
                    else
                    {
                        throw new InvalidOperationException(
                            $"Exchange rate from {card.Currency} to {fromAccount.Currency} is required.");
                    }
                }

                var sourceAmountDeducted = string.Equals(fromAccount.Currency, card.Currency, StringComparison.OrdinalIgnoreCase)
                    ? dto.AmountInCardCurrency
                    : Math.Round(dto.AmountInCardCurrency * rate, 2);

                var tagParts = new List<string> { "cc_repayment" };
                if (dto.StatementId.HasValue) tagParts.Add($"stmt:{dto.StatementId.Value}");
                if (dto.InstallmentItemId.HasValue) tagParts.Add($"inst:{dto.InstallmentItemId.Value}");

                var tx = await _walletService.AddTransactionAsync(userId, new AddTransactionDto
                {
                    AccountId = fromAccount.Id,
                    ToAccountId = card.Id,
                    Title = $"سداد {card.Name}",
                    Description = dto.Note,
                    Amount = sourceAmountDeducted,
                    DestinationAmount = dto.AmountInCardCurrency,
                    Type = "Transfer",
                    Currency = fromAccount.Currency,
                    ExchangeRate = rate,
                    Tags = string.Join(";", tagParts),
                    TransactionDate = dto.TransactionDate ?? DateTime.UtcNow
                });

                // Sync statement & installment statuses after repayment without double-deducting debt
                await _reconciler.ReconcileAsync(userId, accountId);
                var updatedCard = await GetCreditCardAsync(userId, accountId, isTracking: false);

                var limit = updatedCard.CreditLimit ?? 0m;
                return new PayCreditCardResultDto
                {
                    TransactionId = tx.Id,
                    FromAccountId = fromAccount.Id,
                    FromCurrency = fromAccount.Currency,
                    SourceAmountDeducted = sourceAmountDeducted,
                    CreditCardAccountId = card.Id,
                    CardCurrency = card.Currency,
                    CardDebtReduced = dto.AmountInCardCurrency,
                    ExecutionExchangeRate = rate,
                    RemainingCardDebt = updatedCard.Balance,
                    RemainingAvailableCredit = Math.Max(0m, limit - updatedCard.Balance)
                };
            });
        }

        public async Task<CreditCardDetailsDto> UpdateAvailableCreditAsync(string userId, int accountId, UpdateAvailableCreditDto dto)
        {
            await ExecuteInCardTransactionAsync(async () =>
            {
                var card = await GetCreditCardAsync(userId, accountId, isTracking: true);
                var creditLimit = card.CreditLimit ?? 0m;

                if (!dto.ConfirmOnly)
                {
                    if (dto.NewAvailableCredit < 0m)
                        throw new ArgumentException("Available credit cannot be negative.");
                    if (dto.NewAvailableCredit > creditLimit)
                        throw new ArgumentException("Available credit cannot exceed credit limit.");

                    var targetDebt = creditLimit - dto.NewAvailableCredit;
                    var delta = targetDebt - card.Balance;

                    card.Balance = targetDebt;
                    card.CreditBalanceConfirmed = true;
                    card.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(card);

                    if (delta != 0m)
                    {
                        var adjTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = card.Id,
                            Title = "Credit balance adjustment",
                            Description = dto.Note ?? "Updated available credit",
                            Amount = Math.Abs(delta),
                            Currency = card.Currency,
                            Type = delta > 0m ? "Expense" : "Income",
                            Tags = "balance_adjustment;cc_adjustment",
                            TransactionDate = dto.TransactionDate ?? DateTime.UtcNow,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _txRepo.CreateAsync(adjTx);
                        await _txRepo.SaveAsync();
                    }
                }
                else
                {
                    card.CreditBalanceConfirmed = true;
                    card.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(card);
                    await _accountRepo.SaveAsync();
                }
            });

            return await GetCreditCardDetailsAsync(userId, accountId);
        }

        public async Task<CreditCardDetailsDto> SplitExistingBalanceAsync(string userId, int accountId, SplitExistingCreditBalanceDto dto)
        {
            await ExecuteInCardTransactionAsync(async () =>
            {
                var card = await GetCreditCardAsync(userId, accountId, isTracking: true);

                var unpaidStatementAmount = (!dto.PreviousStatementPaid &&
                    dto.PreviousStatementAmount.HasValue &&
                    dto.PreviousStatementAmount.Value > 0m)
                    ? dto.PreviousStatementAmount.Value
                    : 0m;
                var installmentsTotal = dto.InstallmentPlans?.Sum(p => p.TotalAmount + p.InterestAmount) ?? 0m;

                if (unpaidStatementAmount + installmentsTotal > card.Balance)
                {
                    throw new InvalidOperationException(
                        $"Unpaid bill and installment obligations ({unpaidStatementAmount + installmentsTotal:0.##} {card.Currency}) exceed current card debt ({card.Balance:0.##} {card.Currency}).");
                }

                if (dto.PreviousStatementAmount.HasValue && dto.PreviousStatementAmount.Value > 0m)
                {
                    var closing = dto.ClosingDate ?? DateTime.UtcNow.Date;
                    var due = dto.DueDate ?? closing.AddDays(25);
                    await AddStatementBillAsync(userId, accountId, new AddCreditCardStatementDto
                    {
                        ClosingDate = closing,
                        DueDate = due,
                        StatementAmount = dto.PreviousStatementAmount.Value,
                        IsPaid = dto.PreviousStatementPaid,
                        Note = dto.PreviousStatementPaid
                            ? "Opening statement (already paid)"
                            : "Existing balance statement"
                    });
                }

                if (dto.InstallmentPlans != null)
                {
                    foreach (var plan in dto.InstallmentPlans)
                    {
                        await TrackInstallmentAsync(userId, accountId, new TrackInstallmentDto
                        {
                            Title = plan.Title,
                            TotalAmount = plan.TotalAmount,
                            InstallmentCount = plan.InstallmentCount,
                            InterestAmount = plan.InterestAmount,
                            PurchaseDate = plan.PurchaseDate,
                            StartDate = plan.StartDate,
                            Mode = "already_included",
                            CategoryId = plan.CategoryId,
                            Note = plan.Note
                        });
                    }
                }

                card.CreditBalanceConfirmed = true;
                card.UpdatedAt = DateTime.UtcNow;
                await _accountRepo.UpdateAsync(card);
                await _accountRepo.SaveAsync();
            });

            return await GetCreditCardDetailsAsync(userId, accountId);
        }

        public async Task<CreditCardDetailsDto> SetDefaultPaymentAccountAsync(string userId, int accountId, SetDefaultPaymentAccountDto dto)
        {
            var card = await GetCreditCardAsync(userId, accountId, isTracking: true);

            if (dto.DefaultPaymentAccountId.HasValue)
            {
                if (dto.DefaultPaymentAccountId.Value == accountId)
                    throw new ArgumentException("A credit card cannot be its own default payment account.");

                var paymentAccount = await _accountRepo.GetAsync(
                    a => a.Id == dto.DefaultPaymentAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: false);

                if (paymentAccount == null)
                    throw new KeyNotFoundException("Default payment account was not found.");

                if (!IsLiquidPaymentAccount(paymentAccount))
                    throw new InvalidOperationException("Default payment account must be an active liquid financial account (cash, bank, or e-wallet).");

                card.DefaultPaymentAccountId = paymentAccount.Id;
            }
            else
            {
                card.DefaultPaymentAccountId = null;
            }

            card.UpdatedAt = DateTime.UtcNow;
            await _accountRepo.UpdateAsync(card);
            await _accountRepo.SaveAsync();

            return await GetCreditCardDetailsAsync(userId, accountId);
        }

        public async Task<List<CreditCardUpcomingItemDto>> GetUpcomingCreditCardItemsAsync(string userId)
        {
            var cards = (await _accountRepo.GetAllAsync(
                a => a.UserId == userId && !a.IsDeleted && a.Type == "credit_card",
                isTracking: false)) ?? new List<Account>();

            var all = new List<CreditCardUpcomingItemDto>();
            foreach (var card in cards)
            {
                var details = await GetCreditCardDetailsAsync(userId, card.Id);
                all.AddRange(details.UpcomingItems);
            }
            return all.OrderBy(i => i.DueDate).ToList();
        }
    }
}
