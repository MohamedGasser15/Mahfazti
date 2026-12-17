// Application/Services/WalletService.cs
using System;
using System.Collections.Generic;
using System.Linq;
using System.Linq.Expressions;
using System.Threading.Tasks;
using Microsoft.Extensions.Logging;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Core.Services
{
    public class WalletService : IWalletService
    {
        private readonly IRepository<WalletTransaction> _transactionRepository;
        private readonly IRepository<Category> _categoryRepository;
        private readonly IRepository<Account> _accountRepository;
        private readonly ILogger<WalletService> _logger;
        private readonly IRepository<AccountAssetTransaction>? _assetTxRepo;
        private readonly IPreciousMetalsService? _metalsService;
        private readonly ICreditCardInstallmentReconciler? _ccReconciler;
        private readonly IRepository<PortfolioTransaction>? _portfolioTxRepo;
        private readonly IRepository<SavingsGoalTransaction>? _goalTxRepo;
        private readonly IRepository<Currency>? _currencyRepository;
        private readonly IRepository<DailyExchangeRateHistory>? _dailyRateHistoryRepo;

        public WalletService(
            IRepository<WalletTransaction> transactionRepository,
            IRepository<Category> categoryRepository,
            IRepository<Account> accountRepository,
            ILogger<WalletService> logger,
            IRepository<AccountAssetTransaction>? assetTxRepo = null,
            IPreciousMetalsService? metalsService = null,
            ICreditCardInstallmentReconciler? ccReconciler = null,
            IRepository<PortfolioTransaction>? portfolioTxRepo = null,
            IRepository<SavingsGoalTransaction>? goalTxRepo = null,
            IRepository<Currency>? currencyRepository = null,
            IRepository<DailyExchangeRateHistory>? dailyRateHistoryRepo = null)
        {
            _transactionRepository = transactionRepository;
            _categoryRepository = categoryRepository;
            _accountRepository = accountRepository;
            _logger = logger;
            _assetTxRepo = assetTxRepo;
            _metalsService = metalsService;
            _ccReconciler = ccReconciler;
            _portfolioTxRepo = portfolioTxRepo;
            _goalTxRepo = goalTxRepo;
            _currencyRepository = currencyRepository;
            _dailyRateHistoryRepo = dailyRateHistoryRepo;
        }

        private static DateTime? NormalizeUtc(DateTime? dt)
        {
            if (!dt.HasValue) return null;
            return dt.Value.Kind switch
            {
                DateTimeKind.Utc => dt.Value,
                DateTimeKind.Local => dt.Value.ToUniversalTime(),
                _ => DateTime.SpecifyKind(dt.Value, DateTimeKind.Utc)
            };
        }

        private const int FxMaxCarryForwardDays = 4;

        private async Task<decimal> ResolveTransactionExchangeRateAsync(
            string currencyCode,
            decimal? requestedRate,
            DateTime effectiveDateUtc)
        {
            if (requestedRate.HasValue && requestedRate.Value > 0m)
            {
                return requestedRate.Value;
            }
            if (string.IsNullOrWhiteSpace(currencyCode) ||
                string.Equals(currencyCode.Trim(), "EGP", StringComparison.OrdinalIgnoreCase))
            {
                return 1.0m;
            }

            var normalized = currencyCode.Trim().ToUpperInvariant();
            var targetDay = effectiveDateUtc.Date;
            if (_dailyRateHistoryRepo != null)
            {
                var dayEnd = DateTime.SpecifyKind(targetDay, DateTimeKind.Utc).AddDays(1);
                var earliestValidDay = targetDay < DateTime.UtcNow.Date
                    ? targetDay.AddDays(-FxMaxCarryForwardDays)
                    : targetDay;
                var dayStart = DateTime.SpecifyKind(earliestValidDay, DateTimeKind.Utc);
                var historical = await _dailyRateHistoryRepo.GetAllAsync(
                    r => r.CurrencyCode == normalized && r.RateDate >= dayStart && r.RateDate < dayEnd,
                    orderBy: q => q.OrderByDescending(r => r.RateDate).ThenByDescending(r => r.Id),
                    isTracking: false);
                var latestValidRate = historical.FirstOrDefault(r => r.ExchangeRateToEgp > 0m);
                if (latestValidRate != null)
                {
                    return latestValidRate.ExchangeRateToEgp;
                }
            }

            // Never apply today's live rate as a historical rate for backdated transactions.
            if (targetDay < DateTime.UtcNow.Date)
            {
                return 0m;
            }

            if (_currencyRepository != null)
            {
                var currency = await _currencyRepository.GetAsync(c => c.Code == normalized, isTracking: false);
                if (currency != null && currency.ExchangeRateToEgp > 0m)
                {
                    return currency.ExchangeRateToEgp;
                }
            }
            if (_metalsService != null)
            {
                var liveRate = await _metalsService.GetExchangeRateAsync(normalized, "EGP");
                if (liveRate.HasValue && liveRate.Value > 0m)
                {
                    return liveRate.Value;
                }
            }

            // Do NOT fabricate 1.0m when no valid rate exists for a non-EGP currency;
            // BudgetService treats ExchangeRate <= 0 as unconverted (HasUnconvertedCurrencies = true).
            return 0m;
        }

        public async Task<WalletHomeDataDto> GetHomeDataAsync(
            string userId,
            int? accountId = null,
            DateTime? fromDate = null,
            DateTime? toDate = null)
        {
            try
            {
                _logger.LogInformation("Getting home data for user {UserId}, account: {AccountId}, from: {From}, to: {To}",
                    userId, accountId, fromDate, toDate);

                var now = DateTime.UtcNow;
                var start = fromDate ?? new DateTime(now.Year, now.Month, 1, 0, 0, 0, DateTimeKind.Utc);
                var end = toDate ?? new DateTime(start.Year, start.Month, 1, 0, 0, 0, DateTimeKind.Utc).AddMonths(1).AddTicks(-1);

                var homeBalance = await GetHomeBalanceSummaryAsync(userId, accountId);

                Expression<Func<WalletTransaction, bool>> filter = t =>
                    t.UserId == userId && !t.IsDeleted &&
                    t.TransactionDate >= start &&
                    t.TransactionDate <= end;

                if (accountId.HasValue)
                {
                    filter = filter.AndAlso(t => t.AccountId == accountId || t.ToAccountId == accountId);
                }

                var allMatching = (await _transactionRepository.GetAllAsync(
                    filter: filter,
                    includeProperties: "Category",
                    isTracking: false)) ?? new List<WalletTransaction>();
                var totalCount = allMatching.Count;

                var recentTransactions = (await _transactionRepository.GetAllAsync(
                    filter: filter,
                    includeProperties: "Category,Account,ToAccount",
                    orderBy: q => q.OrderByDescending(t => t.TransactionDate).ThenByDescending(t => t.CreatedAt),
                    take: 5,
                    isTracking: false
                )) ?? new List<WalletTransaction>();

                var (periodDeposits, periodWithdrawals) = ComputeCashflowTotals(allMatching, accountId);

                return new WalletHomeDataDto
                {
                    Balance = new WalletBalanceDto
                    {
                        TotalBalance = homeBalance.TotalBalance,
                        TotalDeposits = periodDeposits,
                        TotalWithdrawals = periodWithdrawals,
                        BaseCurrency = homeBalance.BaseCurrency,
                        ConversionStatus = homeBalance.ConversionStatus,
                        UnconvertedCurrencies = homeBalance.UnconvertedCurrencies,
                        BalancesByCurrency = homeBalance.BalancesByCurrency
                    },
                    RecentTransactions = recentTransactions.Select(MapToDto).ToList(),
                    TotalTransactionCount = totalCount
                };
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error getting home data for user {UserId}", userId);
                throw;
            }
        }

        private async Task<(decimal TotalBalance, string BaseCurrency, string ConversionStatus, List<string> UnconvertedCurrencies, Dictionary<string, decimal> BalancesByCurrency)> GetHomeBalanceSummaryAsync(string userId, int? accountId)
        {
            const string baseCurrency = "EGP";
            if (accountId.HasValue)
            {
                var account = await _accountRepository.GetAsync(
                    a => a.Id == accountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: false);
                if (account != null)
                {
                    var accCurr = string.IsNullOrWhiteSpace(account.Currency)
                        ? baseCurrency
                        : account.Currency.Trim().ToUpperInvariant();
                    return (
                        account.Balance,
                        accCurr,
                        "complete",
                        new List<string>(),
                        new Dictionary<string, decimal>(StringComparer.OrdinalIgnoreCase) { [accCurr] = account.Balance });
                }
            }

            var accounts = (await _accountRepository.GetAllAsync(
                a => a.UserId == userId && !a.IsDeleted,
                isTracking: false)) ?? new List<Account>();

            if (accounts.Count == 0)
            {
                var fallback = await GetBalanceAsync(userId, accountId);
                return (
                    fallback.TotalBalance,
                    fallback.BaseCurrency,
                    fallback.ConversionStatus,
                    fallback.UnconvertedCurrencies,
                    fallback.BalancesByCurrency);
            }

            var financialAccounts = accounts.Where(a =>
                !string.Equals(a.Type, "gold", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "silver", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "investment", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "portfolio", StringComparison.OrdinalIgnoreCase) &&
                string.IsNullOrEmpty(a.PropertyCategory));

            var summary = await ComputeSpendableBalanceSummaryAsync(financialAccounts, baseCurrency);
            return (
                summary.TotalBalance,
                baseCurrency,
                summary.ConversionStatus,
                summary.UnconvertedCurrencies,
                summary.BalancesByCurrency);
        }

        public async Task<WalletBalanceDto> GetBalanceAsync(string userId, int? accountId = null)
        {
            try
            {
                if (accountId.HasValue)
                {
                    var account = await _accountRepository.GetAsync(
                        a => a.Id == accountId.Value && a.UserId == userId && !a.IsDeleted,
                        isTracking: false
                    );

                    if (account != null)
                    {
                        var accTx = (await _transactionRepository.GetAllAsync(
                            t => t.UserId == userId && !t.IsDeleted && (t.AccountId == accountId || t.ToAccountId == accountId),
                            includeProperties: "Category",
                            isTracking: false
                        )) ?? new List<WalletTransaction>();

                        var (deposits, withdrawals) = ComputeCashflowTotals(accTx, accountId);

                        return new WalletBalanceDto
                        {
                            TotalBalance = account.Balance,
                            TotalDeposits = deposits,
                            TotalWithdrawals = withdrawals
                        };
                    }
                }

                // Overall balance from financial accounts (excludes precious metals)
                var accounts = (await _accountRepository.GetAllAsync(
                    a => a.UserId == userId && !a.IsDeleted,
                    isTracking: false
                )) ?? new List<Account>();

                decimal totalBalance = 0m;
                string baseCurrency = "EGP";
                string conversionStatus = "complete";
                var unconvertedCurrencies = new List<string>();
                var balancesByCurrency = new Dictionary<string, decimal>(StringComparer.OrdinalIgnoreCase);

                var financialAccounts = accounts.Where(a =>
                    !string.Equals(a.Type, "gold", StringComparison.OrdinalIgnoreCase) &&
                    !string.Equals(a.Type, "silver", StringComparison.OrdinalIgnoreCase) &&
                    !string.Equals(a.Type, "investment", StringComparison.OrdinalIgnoreCase) &&
                    !string.Equals(a.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                    !string.Equals(a.Type, "portfolio", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "portfolio", StringComparison.OrdinalIgnoreCase) &&
                    string.IsNullOrEmpty(a.PropertyCategory)).ToList();

                if (financialAccounts.Any())
                {
                    var spendableSummary = await ComputeSpendableBalanceSummaryAsync(financialAccounts, baseCurrency);
                    totalBalance = spendableSummary.TotalBalance;
                    conversionStatus = spendableSummary.ConversionStatus;
                    unconvertedCurrencies = spendableSummary.UnconvertedCurrencies;
                    balancesByCurrency = spendableSummary.BalancesByCurrency;
                }

                var allTx = (await _transactionRepository.GetAllAsync(
                    t => t.UserId == userId && !t.IsDeleted,
                    includeProperties: "Category",
                    isTracking: false
                )) ?? new List<WalletTransaction>();

                var (totalDep, totalWth) = ComputeCashflowTotals(allTx, null);

                if (!accounts.Any())
                {
                    totalBalance = totalDep - totalWth;
                }

                return new WalletBalanceDto
                {
                    TotalDeposits = totalDep,
                    TotalWithdrawals = totalWth,
                    TotalBalance = totalBalance,
                    BaseCurrency = baseCurrency,
                    ConversionStatus = conversionStatus,
                    UnconvertedCurrencies = unconvertedCurrencies,
                    BalancesByCurrency = balancesByCurrency
                };
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error getting balance for user {UserId}", userId);
                throw;
            }
        }

        public async Task<WalletTransactionDto?> GetTransactionByIdAsync(int id, string userId)
        {
            var transaction = await _transactionRepository.GetAsync(
                filter: t => t.Id == id && t.UserId == userId && !t.IsDeleted,
                includeProperties: "Category,Account,ToAccount",
                isTracking: false
            );
            return transaction == null ? null : MapToDto(transaction);
        }

        public async Task<TransactionListResponseDto> GetTransactionsAsync(string userId, TransactionFilterDto filter)
        {
            Expression<Func<WalletTransaction, bool>> predicate = t =>
                t.UserId == userId && !t.IsDeleted;

            if (filter.AccountId.HasValue)
            {
                var accId = filter.AccountId.Value;
                predicate = predicate.AndAlso(t => t.AccountId == accId || t.ToAccountId == accId);
            }

            if (!string.IsNullOrEmpty(filter.Type))
            {
                var type = filter.Type;
                if (type.Equals("Income", StringComparison.OrdinalIgnoreCase))
                {
                    predicate = predicate.AndAlso(t =>
                        (t.Type == "Deposit" || t.Type == "Income") &&
                        (t.Tags == null || !t.Tags.Contains("balance_adjustment")));
                }
                else if (type.Equals("Expense", StringComparison.OrdinalIgnoreCase))
                {
                    predicate = predicate.AndAlso(t =>
                        (t.Type == "Withdrawal" || t.Type == "Expense") &&
                        (t.Tags == null || !t.Tags.Contains("balance_adjustment")));
                }
                else
                {
                    predicate = predicate.AndAlso(t =>
                        t.Type == type &&
                        (type != "Deposit" && type != "Withdrawal" ||
                         t.Tags == null || !t.Tags.Contains("balance_adjustment")));
                }
            }

            if (filter.CategoryId.HasValue)
            {
                predicate = predicate.AndAlso(t => t.CategoryId == filter.CategoryId.Value);
            }

            if (!string.IsNullOrWhiteSpace(filter.SearchQuery))
            {
                var q = filter.SearchQuery.Trim().ToLower();
                predicate = predicate.AndAlso(t =>
                    (t.Title != null && t.Title.ToLower().Contains(q)) ||
                    (t.Description != null && t.Description.ToLower().Contains(q)) ||
                    (t.Category != null &&
                     (t.Category.NameEn.ToLower().Contains(q) ||
                      t.Category.NameAr.ToLower().Contains(q))));
            }

            if (filter.FromDate.HasValue)
            {
                predicate = predicate.AndAlso(t => t.TransactionDate >= filter.FromDate.Value);
            }

            if (filter.ToDate.HasValue)
            {
                predicate = predicate.AndAlso(t => t.TransactionDate <= filter.ToDate.Value);
            }

            var allMatches = (await _transactionRepository.GetAllAsync(filter: predicate, isTracking: false)) ?? new List<WalletTransaction>();
            var totalCount = allMatches.Count;

            var transactions = (await _transactionRepository.GetAllAsync(
                filter: predicate,
                includeProperties: "Category,Account,ToAccount",
                orderBy: q => q.OrderByDescending(t => t.TransactionDate).ThenByDescending(t => t.CreatedAt),
                isTracking: false
            )) ?? new List<WalletTransaction>();

            var (totalReceived, totalSpent) = ComputeCashflowTotals(transactions, filter.AccountId);
            var unconvertedCurrencies = transactions
                .Where(t => !SpendingAccountingRules.IsExcludedFromSpending(t))
                .Where(t =>
                    (SpendingAccountingRules.IsTransfer(t) && t.TransferFee > 0m &&
                     (!filter.AccountId.HasValue || t.AccountId == filter.AccountId.Value)) ||
                    SpendingAccountingRules.IsExpense(t) ||
                    SpendingAccountingRules.IsRefund(t) ||
                    SpendingAccountingRules.IsDepositOrIncome(t))
                .Where(t => !SpendingAccountingRules.TryResolveBaseRate(t, out _))
                .Select(t => t.Currency?.Trim().ToUpperInvariant())
                .Where(c => !string.IsNullOrWhiteSpace(c))
                .Distinct()
                .OrderBy(c => c)
                .Select(c => c!)
                .ToList();

            var paged = transactions
                .Skip((filter.Page - 1) * filter.PageSize)
                .Take(filter.PageSize)
                .ToList();

            return new TransactionListResponseDto
            {
                Transactions = paged.Select(MapToDto).ToList(),
                TotalCount = totalCount,
                Page = filter.Page,
                PageSize = filter.PageSize,
                TotalSpent = totalSpent,
                TotalReceived = totalReceived,
                UnconvertedCurrencies = unconvertedCurrencies
            };
        }

        private static (decimal TotalDeposits, decimal TotalWithdrawals) ComputeCashflowTotals(
            IEnumerable<WalletTransaction> transactions,
            int? accountId) => SpendingAccountingRules.ComputeCashflowTotals(transactions, accountId);

        public async Task<WalletTransactionDto> AddTransactionAsync(string userId, AddTransactionDto dto)
        {
            await EnsureNoPortfolioAccountsAsync(userId, dto.AccountId, dto.ToAccountId);

            var category = dto.CategoryId.HasValue
                ? await _categoryRepository.GetAsync(c => c.Id == dto.CategoryId.Value, isTracking: false)
                : null;

            var title = !string.IsNullOrWhiteSpace(dto.Title)
                ? dto.Title.Trim()
                : GenerateTitle(dto.Type, category);

            var sourceAccountSnapshot = dto.AccountId.HasValue
                ? await _accountRepository.GetAsync(a => a.Id == dto.AccountId.Value && a.UserId == userId, isTracking: false)
                : null;

            var effectiveTransactionDate = NormalizeUtc(dto.TransactionDate) ?? DateTime.UtcNow;
            var effectiveCurrency = !string.IsNullOrWhiteSpace(dto.Currency)
                ? dto.Currency.Trim().ToUpperInvariant()
                : (!string.IsNullOrWhiteSpace(sourceAccountSnapshot?.Currency)
                    ? sourceAccountSnapshot!.Currency.Trim().ToUpperInvariant()
                    : "EGP");
            var effectiveExchangeRate = await ResolveTransactionExchangeRateAsync(
                effectiveCurrency,
                dto.ExchangeRate,
                effectiveTransactionDate);

            var transaction = new WalletTransaction
            {
                UserId = userId,
                AccountId = dto.AccountId,
                ToAccountId = dto.ToAccountId,
                Title = title,
                Description = dto.Description,
                Amount = dto.Amount,
                TransferFee = dto.TransferFee,
                Currency = effectiveCurrency,
                ExchangeRate = effectiveExchangeRate,
                DestinationAmount = dto.DestinationAmount,
                Type = dto.Type,
                CategoryId = dto.CategoryId,
                TransactionDate = effectiveTransactionDate,
                ReceiptImageUrl = dto.ReceiptImageUrl,
                RecurringBillId = dto.RecurringBillId,
                IsRecurring = dto.IsRecurring,
                RecurringInterval = dto.RecurringInterval,
                RecurringEndDate = dto.RecurringEndDate,
                Tags = dto.Tags,
                CreatedAt = DateTime.UtcNow
            };

            // Update account balance and persist transaction atomically
            await ExecuteInAccountTransactionAsync(async () =>
            {
                if (dto.AccountId.HasValue)
                {
                    var account = await _accountRepository.GetAsync(a => a.Id == dto.AccountId.Value && a.UserId == userId, isTracking: true);
                    if (account != null)
                    {
                        await ApplyTransactionBalanceImpactAsync(
                            userId,
                            account,
                            dto.Type,
                            dto.Amount,
                            dto.TransferFee,
                            dto.ToAccountId,
                            sign: 1,
                            exchangeRate: effectiveExchangeRate,
                            explicitDestinationAmount: dto.DestinationAmount);
                        account.UpdatedAt = DateTime.UtcNow;
                        await _accountRepository.UpdateAsync(account);
                    }
                }

                await _transactionRepository.CreateAsync(transaction);
                await _transactionRepository.SaveAsync();
                await ReconcileAffectedCreditCardsAsync(userId, dto.AccountId, dto.ToAccountId);
            });

            var created = await _transactionRepository.GetAsync(
                filter: t => t.Id == transaction.Id,
                includeProperties: "Category,Account,ToAccount",
                isTracking: false
            );

            return MapToDto(created ?? transaction);
        }

        private const string SavingsGoalTransactionGuardMessage =
            "Savings goal transactions must be changed from the goal details screen so goal cash, account balances, and history stay in sync.";

        private async Task EnsureNoSavingsGoalLinkAsync(WalletTransaction transaction)
        {
            // The tag also protects historical entries if the ledger is temporarily unavailable.
            if (transaction.Tags?.Split(';').Any(part =>
                    part.Trim().StartsWith("goal:", StringComparison.OrdinalIgnoreCase)) == true)
                throw new InvalidOperationException(SavingsGoalTransactionGuardMessage);

            if (_goalTxRepo == null) return;
            var linked = await _goalTxRepo.GetAsync(
                t => t.UserId == transaction.UserId &&
                     (t.WalletTransactionId == transaction.Id ||
                      t.SecondaryWalletTransactionId == transaction.Id),
                isTracking: false);
            if (linked != null)
                throw new InvalidOperationException(SavingsGoalTransactionGuardMessage);
        }

        private const string PortfolioTransferGuardMessage =
            "Portfolio deposits, withdrawals, buys, and sells must be managed from the portfolio details screen so portfolio cash, holdings, and history stay in sync.";

        private async Task EnsureNoPortfolioLinkAsync(int walletTransactionId, string userId)
        {
            if (_portfolioTxRepo == null) return;
            var linkedPortfolioTx = await _portfolioTxRepo.GetAsync(
                p => p.WalletTransactionId == walletTransactionId && p.UserId == userId && !p.IsDeleted,
                isTracking: false);
            if (linkedPortfolioTx != null)
            {
                throw new InvalidOperationException(PortfolioTransferGuardMessage);
            }
        }

        private async Task EnsureNoPortfolioAccountsAsync(string userId, params int?[] accountIds)
        {
            var ids = accountIds
                .Where(id => id.HasValue)
                .Select(id => id!.Value)
                .Distinct()
                .ToList();
            if (ids.Count == 0) return;

            var linked = await _accountRepository.GetAllAsync(
                a => a.UserId == userId && ids.Contains(a.Id),
                isTracking: false);
            if (linked.Any(a => string.Equals(a.Type, "portfolio", StringComparison.OrdinalIgnoreCase)))
            {
                throw new InvalidOperationException(PortfolioTransferGuardMessage);
            }
            if (linked.Any(a => string.Equals(a.Type, "certificate", StringComparison.OrdinalIgnoreCase)))
            {
                throw new InvalidOperationException("Certificate balances can only be changed through certificate operations.");
            }
        }

        public async Task<WalletTransactionDto> UpdateTransactionAsync(int id, string userId, AddTransactionDto dto)
        {
            var transaction = await _transactionRepository.GetAsync(
                filter: t => t.Id == id && t.UserId == userId && !t.IsDeleted,
                isTracking: true
            );

            if (transaction == null)
                throw new KeyNotFoundException("Transaction not found");

            if (SpendingAccountingRules.HasExactTag(transaction.Tags, "balance_adjustment") ||
                SpendingAccountingRules.HasExactTag(transaction.Tags, "opening_balance"))
                throw new InvalidOperationException("Balance adjustments have fixed amounts. Delete the adjustment and create a new one instead.");

            await EnsureNoSavingsGoalLinkAsync(transaction);
            await EnsureNoPortfolioLinkAsync(transaction.Id, userId);
            await EnsureNoPortfolioAccountsAsync(
                userId,
                transaction.AccountId,
                transaction.ToAccountId,
                dto.AccountId,
                dto.ToAccountId);

            var pendingAccounts = new Dictionary<int, (Account Account, decimal PendingBalance)>();

            async Task StageImpactAsync(
                int? accId,
                string txType,
                decimal txAmount,
                decimal txFee,
                int? destAccId,
                int sign,
                decimal exchangeRate,
                decimal? explicitDestinationAmount)
            {
                if (!accId.HasValue) return;

                if (!pendingAccounts.TryGetValue(accId.Value, out var srcEntry))
                {
                    var loaded = await _accountRepository.GetAsync(a => a.Id == accId.Value && a.UserId == userId, isTracking: true);
                    if (loaded == null) return;
                    srcEntry = (loaded, loaded.Balance);
                    pendingAccounts[accId.Value] = srcEntry;
                }

                if (txType.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase) || txType.Equals("Expense", StringComparison.OrdinalIgnoreCase))
                {
                    var delta = -sign * (txAmount + txFee);
                    pendingAccounts[accId.Value] = (
                        srcEntry.Account,
                        srcEntry.PendingBalance + (IsCreditCardAccount(srcEntry.Account) ? -delta : delta));
                }
                else if (txType.Equals("Deposit", StringComparison.OrdinalIgnoreCase) || txType.Equals("Income", StringComparison.OrdinalIgnoreCase))
                {
                    var delta = sign * txAmount;
                    pendingAccounts[accId.Value] = (
                        srcEntry.Account,
                        srcEntry.PendingBalance + (IsCreditCardAccount(srcEntry.Account) ? -delta : delta));
                }
                else if (txType.Equals("Transfer", StringComparison.OrdinalIgnoreCase))
                {
                    var srcDelta = -sign * (txAmount + txFee);
                    pendingAccounts[accId.Value] = (
                        srcEntry.Account,
                        srcEntry.PendingBalance + (IsCreditCardAccount(srcEntry.Account) ? -srcDelta : srcDelta));

                    if (destAccId.HasValue)
                    {
                        if (!pendingAccounts.TryGetValue(destAccId.Value, out var destEntry))
                        {
                            var loadedDest = await _accountRepository.GetAsync(a => a.Id == destAccId.Value && a.UserId == userId, isTracking: true);
                            if (loadedDest != null)
                            {
                                destEntry = (loadedDest, loadedDest.Balance);
                                pendingAccounts[destAccId.Value] = destEntry;
                            }
                        }

                        if (pendingAccounts.TryGetValue(destAccId.Value, out destEntry))
                        {
                            var destAmount = ResolveTransferDestinationAmount(
                                srcEntry.Account,
                                destEntry.Account,
                                txAmount,
                                exchangeRate,
                                explicitDestinationAmount);
                            var destDelta = sign * destAmount;
                            pendingAccounts[destAccId.Value] = (
                                destEntry.Account,
                                destEntry.PendingBalance + (IsCreditCardAccount(destEntry.Account) ? -destDelta : destDelta));
                        }
                    }
                }
            }

            var oldAccountId = transaction.AccountId;
            var oldToAccountId = transaction.ToAccountId;
            var isCreditCardRepayment =
                !string.IsNullOrWhiteSpace(transaction.Tags) &&
                transaction.Tags.Contains("cc_repayment", StringComparison.OrdinalIgnoreCase);

            var effectiveType = isCreditCardRepayment ? transaction.Type : dto.Type;
            var effectiveAccountId = dto.AccountId ?? (isCreditCardRepayment ? transaction.AccountId : null);
            var effectiveToAccountId = dto.ToAccountId ?? (isCreditCardRepayment ? transaction.ToAccountId : null);
            string effectiveCurrency;
            if (isCreditCardRepayment)
            {
                effectiveCurrency = string.IsNullOrWhiteSpace(transaction.Currency)
                    ? "EGP"
                    : transaction.Currency.Trim().ToUpperInvariant();
            }
            else if (!string.IsNullOrWhiteSpace(dto.Currency))
            {
                effectiveCurrency = dto.Currency.Trim().ToUpperInvariant();
            }
            else if (effectiveAccountId.HasValue)
            {
                var targetAcc = await _accountRepository.GetAsync(
                    a => a.Id == effectiveAccountId.Value && a.UserId == userId,
                    isTracking: false);
                effectiveCurrency = !string.IsNullOrWhiteSpace(targetAcc?.Currency)
                    ? targetAcc!.Currency.Trim().ToUpperInvariant()
                    : (string.IsNullOrWhiteSpace(transaction.Currency) ? "EGP" : transaction.Currency.Trim().ToUpperInvariant());
            }
            else
            {
                effectiveCurrency = string.IsNullOrWhiteSpace(transaction.Currency)
                    ? "EGP"
                    : transaction.Currency.Trim().ToUpperInvariant();
            }

            var effectiveTags = string.IsNullOrWhiteSpace(dto.Tags) && isCreditCardRepayment
                ? transaction.Tags
                : dto.Tags;

            if (dto.ExchangeRate.HasValue && dto.ExchangeRate.Value <= 0m)
            {
                throw new ArgumentException("Exchange rate must be greater than zero.");
            }
            if (dto.DestinationAmount.HasValue && dto.DestinationAmount.Value <= 0m)
            {
                throw new ArgumentException("Destination amount must be greater than zero.");
            }

            var effectiveTransactionDate = dto.TransactionDate.HasValue
                ? (NormalizeUtc(dto.TransactionDate.Value) ?? transaction.TransactionDate)
                : transaction.TransactionDate;
            var sameCurrencyAsOld = string.Equals(effectiveCurrency, transaction.Currency, StringComparison.OrdinalIgnoreCase);
            var sameDateAsOld = !dto.TransactionDate.HasValue || effectiveTransactionDate.Date == transaction.TransactionDate.Date;

            decimal effectiveExchangeRate;
            if (dto.ExchangeRate.HasValue)
            {
                effectiveExchangeRate = dto.ExchangeRate.Value;
            }
            else if (isCreditCardRepayment && transaction.ExchangeRate > 0m)
            {
                effectiveExchangeRate = transaction.ExchangeRate;
            }
            else if (string.Equals(effectiveCurrency, "EGP", StringComparison.OrdinalIgnoreCase))
            {
                effectiveExchangeRate = 1.0m;
            }
            else if (sameCurrencyAsOld && sameDateAsOld && transaction.ExchangeRate > 0m)
            {
                effectiveExchangeRate = transaction.ExchangeRate;
            }
            else
            {
                effectiveExchangeRate = await ResolveTransactionExchangeRateAsync(
                    effectiveCurrency,
                    null,
                    effectiveTransactionDate);
            }

            decimal? effectiveDestinationAmount = dto.DestinationAmount.HasValue
                ? Math.Round(dto.DestinationAmount.Value, 2, MidpointRounding.AwayFromZero)
                : null;

            if (isCreditCardRepayment)
            {
                string? srcCurrency = null;
                string? destCurrency = null;
                if (effectiveAccountId.HasValue)
                {
                    var srcAcc = await _accountRepository.GetAsync(a => a.Id == effectiveAccountId.Value && a.UserId == userId, isTracking: false);
                    srcCurrency = srcAcc?.Currency;
                }
                if (effectiveToAccountId.HasValue)
                {
                    var destAcc = await _accountRepository.GetAsync(a => a.Id == effectiveToAccountId.Value && a.UserId == userId, isTracking: false);
                    destCurrency = destAcc?.Currency;
                }

                var isSameCurrency = !string.IsNullOrWhiteSpace(srcCurrency) &&
                                     !string.IsNullOrWhiteSpace(destCurrency) &&
                                     string.Equals(srcCurrency, destCurrency, StringComparison.OrdinalIgnoreCase);

                var roundedSource = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
                var expectedDest = isSameCurrency || effectiveExchangeRate <= 0m
                    ? roundedSource
                    : Math.Round(dto.Amount / effectiveExchangeRate, 2, MidpointRounding.AwayFromZero);

                if (effectiveDestinationAmount.HasValue)
                {
                    if (isSameCurrency && Math.Abs(effectiveDestinationAmount.Value - roundedSource) > 0.01m)
                    {
                        throw new ArgumentException("Destination amount must match payment amount for same-currency repayments.");
                    }
                    if (!isSameCurrency && Math.Abs(effectiveDestinationAmount.Value - expectedDest) > 0.02m)
                    {
                        throw new ArgumentException("Destination amount conflicts with the transaction exchange rate.");
                    }
                }
                else
                {
                    effectiveDestinationAmount = expectedDest;
                }
            }

            // Stage reversal of old impact and application of new impact without mutating entities yet
            await StageImpactAsync(
                transaction.AccountId,
                transaction.Type,
                transaction.Amount,
                transaction.TransferFee,
                transaction.ToAccountId,
                sign: -1,
                exchangeRate: transaction.ExchangeRate,
                explicitDestinationAmount: transaction.DestinationAmount);

            await StageImpactAsync(
                effectiveAccountId,
                effectiveType,
                dto.Amount,
                dto.TransferFee,
                effectiveToAccountId,
                sign: 1,
                exchangeRate: effectiveExchangeRate,
                explicitDestinationAmount: effectiveDestinationAmount);

            // Validate every affected account before mutating any entity or calling UpdateAsync/SaveAsync
            foreach (var entry in pendingAccounts.Values)
            {
                EnsureCreditCardDebtValid(entry.Account, entry.PendingBalance);
                if (effectiveType.Equals("Transfer", StringComparison.OrdinalIgnoreCase) &&
                    effectiveAccountId == entry.Account.Id)
                {
                    if (!IsCreditCardAccount(entry.Account) && entry.PendingBalance < 0m)
                        throw new InvalidOperationException($"Insufficient balance in {entry.Account.Name} for this transfer.");
                    if (IsCreditCardAccount(entry.Account) && entry.Account.CreditLimit.HasValue &&
                        entry.PendingBalance > entry.Account.CreditLimit.Value)
                        throw new InvalidOperationException($"Credit card transfer exceeds available credit in {entry.Account.Name}.");
                }
                if (effectiveAccountId == entry.Account.Id &&
                    (effectiveType.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase) ||
                     effectiveType.Equals("Expense", StringComparison.OrdinalIgnoreCase)) &&
                    IsCreditCardAccount(entry.Account) &&
                    entry.Account.CreditLimit.HasValue &&
                    entry.PendingBalance > entry.Account.CreditLimit.Value &&
                    entry.PendingBalance > entry.Account.Balance)
                {
                    throw new InvalidOperationException(
                        $"Credit card purchase exceeds available credit ({Math.Max(0m, entry.Account.CreditLimit.Value - entry.Account.Balance):0.##} {entry.Account.Currency}).");
                }
            }

            var category = dto.CategoryId.HasValue
                ? await _categoryRepository.GetAsync(c => c.Id == dto.CategoryId.Value, isTracking: false)
                : null;

            transaction.Title = !string.IsNullOrWhiteSpace(dto.Title) ? dto.Title.Trim() : GenerateTitle(effectiveType, category);
            transaction.Description = dto.Description;
            transaction.Amount = dto.Amount;
            transaction.TransferFee = dto.TransferFee;
            transaction.Type = effectiveType;
            transaction.CategoryId = dto.CategoryId;
            transaction.AccountId = effectiveAccountId;
            transaction.ToAccountId = effectiveToAccountId;
            transaction.Currency = effectiveCurrency;
            transaction.ExchangeRate = effectiveExchangeRate;
            transaction.DestinationAmount = effectiveDestinationAmount;
            transaction.ReceiptImageUrl = dto.ReceiptImageUrl;
            transaction.Tags = effectiveTags;
            if (dto.TransactionDate.HasValue)
            {
                transaction.TransactionDate = NormalizeUtc(dto.TransactionDate.Value) ?? transaction.TransactionDate;
            }
            transaction.UpdatedAt = DateTime.UtcNow;

            await ExecuteInAccountTransactionAsync(async () =>
            {
                foreach (var entry in pendingAccounts.Values)
                {
                    entry.Account.Balance = entry.PendingBalance;
                    await _accountRepository.UpdateAsync(entry.Account);
                }

                await _transactionRepository.UpdateAsync(transaction);
                await _transactionRepository.SaveAsync();
                await ReconcileAffectedCreditCardsAsync(userId, transaction.AccountId, transaction.ToAccountId);
                await ReconcileAffectedCreditCardsAsync(userId, oldAccountId, oldToAccountId, effectiveAccountId, effectiveToAccountId);
            });

            var updated = await _transactionRepository.GetAsync(
                filter: t => t.Id == transaction.Id,
                includeProperties: "Category,Account,ToAccount",
                isTracking: false
            );

            return MapToDto(updated ?? transaction);
        }

        public async Task<WalletTransactionDto> UpdateBalanceAdjustmentMetadataAsync(
            int id, string userId, UpdateBalanceAdjustmentMetadataDto dto)
        {
            var transaction = await _transactionRepository.GetAsync(
                t => t.Id == id && t.UserId == userId && !t.IsDeleted,
                isTracking: true);
            if (transaction == null)
                throw new KeyNotFoundException("Transaction not found");
            if (!SpendingAccountingRules.HasExactTag(transaction.Tags, "balance_adjustment") &&
                !SpendingAccountingRules.HasExactTag(transaction.Tags, "opening_balance"))
                throw new InvalidOperationException("This transaction is not a balance adjustment.");
            if (string.IsNullOrWhiteSpace(dto.Title))
                throw new InvalidOperationException("Description is required.");
            if (dto.TransactionDate == default)
                throw new InvalidOperationException("Transaction date is required.");

            transaction.Title = dto.Title.Trim();
            transaction.Description = string.IsNullOrWhiteSpace(dto.Description)
                ? null
                : dto.Description.Trim();
            transaction.TransactionDate = NormalizeUtc(dto.TransactionDate)!.Value;
            transaction.UpdatedAt = DateTime.UtcNow;
            await _transactionRepository.UpdateAsync(transaction);
            await _transactionRepository.SaveAsync();
            var updated = await _transactionRepository.GetAsync(
                t => t.Id == id && t.UserId == userId && !t.IsDeleted,
                includeProperties: "Category,Account,ToAccount",
                isTracking: false);
            return MapToDto(updated ?? transaction);
        }

        public async Task<WalletTransactionDto> TransferAsync(string userId, TransferRequestDto dto)
        {
            if (dto.FromAccountId == dto.ToAccountId)
                throw new InvalidOperationException("Source and destination accounts must be different.");
            if (dto.Amount <= 0m || dto.TransferFee < 0m)
                throw new InvalidOperationException("Transfer amount must be positive and the fee cannot be negative.");

            var fromAccount = await _accountRepository.GetAsync(a => a.Id == dto.FromAccountId && a.UserId == userId, isTracking: true);
            var toAccount = await _accountRepository.GetAsync(a => a.Id == dto.ToAccountId && a.UserId == userId, isTracking: true);

            if (fromAccount == null || toAccount == null)
                throw new InvalidOperationException("Source or destination account was not found.");

            if (string.Equals(fromAccount.Type, "portfolio", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(toAccount.Type, "portfolio", StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException(PortfolioTransferGuardMessage);
            }

            if (string.Equals(toAccount.Type, "certificate", StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException("Cannot transfer funds directly into a bank certificate.");
            }

            if (string.Equals(fromAccount.Type, "certificate", StringComparison.OrdinalIgnoreCase))
            {
                var isMatured = string.Equals(fromAccount.Status, "matured", StringComparison.OrdinalIgnoreCase) ||
                    (fromAccount.CertificateMaturityDate.HasValue && fromAccount.CertificateMaturityDate.Value.Date <= DateTime.UtcNow.Date);
                if (!isMatured)
                {
                    throw new InvalidOperationException("Certificate principal cannot be transferred before maturity.");
                }
                if (dto.Amount <= 0m || dto.TransferFee < 0m)
                {
                    throw new InvalidOperationException("Transfer amount must be greater than zero.");
                }
                if (!string.Equals(fromAccount.Currency, toAccount.Currency, StringComparison.OrdinalIgnoreCase))
                {
                    throw new InvalidOperationException($"Currency mismatch: certificate is in {fromAccount.Currency} while destination account is in {toAccount.Currency}.");
                }
            }

            var nextFromBalance = CalculateNextBalance(fromAccount, -(dto.Amount + dto.TransferFee));
            var nextToBalance = CalculateNextBalance(toAccount, dto.Amount);
            EnsureCreditCardDebtValid(fromAccount, nextFromBalance);
            EnsureCreditCardDebtValid(toAccount, nextToBalance);
            if (!IsCreditCardAccount(fromAccount) && nextFromBalance < 0m)
            {
                throw new InvalidOperationException(
                    $"Insufficient balance in {fromAccount.Name}. Available balance is {fromAccount.Balance:0.##} {fromAccount.Currency}; transfer plus fee requires {(dto.Amount + dto.TransferFee):0.##} {fromAccount.Currency}.");
            }
            if (IsCreditCardAccount(fromAccount) && fromAccount.CreditLimit.HasValue &&
                nextFromBalance > fromAccount.CreditLimit.Value)
            {
                throw new InvalidOperationException(
                    $"Credit card transfer exceeds available credit ({Math.Max(0m, fromAccount.CreditLimit.Value - fromAccount.Balance):0.##} {fromAccount.Currency}).");
            }

            var title = !string.IsNullOrWhiteSpace(dto.Title)
                ? dto.Title.Trim()
                : $"تحويل من {fromAccount.Name} إلى {toAccount.Name}";

            var tx = new WalletTransaction
            {
                UserId = userId,
                AccountId = dto.FromAccountId,
                ToAccountId = dto.ToAccountId,
                Title = title,
                Description = dto.Note,
                Amount = dto.Amount,
                TransferFee = dto.TransferFee,
                Currency = fromAccount.Currency,
                Type = "Transfer",
                TransactionDate = dto.TransactionDate ?? DateTime.UtcNow,
                CreatedAt = DateTime.UtcNow
            };

            await ExecuteInAccountTransactionAsync(async () =>
            {
                fromAccount.Balance = nextFromBalance;
                toAccount.Balance = nextToBalance;
                if (string.Equals(fromAccount.Type, "certificate", StringComparison.OrdinalIgnoreCase))
                {
                    fromAccount.Status = "matured";
                    fromAccount.CertificateMaturityAcknowledged = true;
                    fromAccount.CertificateSubscriptionActive = false;
                    fromAccount.CertificateAutoAddIncome = false;
                    fromAccount.CertificateNextPayoutDate = null;
                }

                fromAccount.UpdatedAt = DateTime.UtcNow;
                toAccount.UpdatedAt = DateTime.UtcNow;

                await _accountRepository.UpdateAsync(fromAccount);
                await _accountRepository.UpdateAsync(toAccount);

                await _transactionRepository.CreateAsync(tx);
                await _transactionRepository.SaveAsync();
                await ReconcileAffectedCreditCardsAsync(userId, dto.FromAccountId, dto.ToAccountId);
            });

            var created = await _transactionRepository.GetAsync(t => t.Id == tx.Id, includeProperties: "Account,ToAccount", isTracking: false);
            return MapToDto(created!);
        }

        public async Task<bool> DeleteTransactionAsync(int id, string userId)
        {
            var transaction = await _transactionRepository.GetAsync(
                filter: t => t.Id == id && t.UserId == userId && !t.IsDeleted,
                isTracking: true
            );

            if (transaction == null)
                return false;

            await EnsureNoSavingsGoalLinkAsync(transaction);
            await EnsureNoPortfolioLinkAsync(transaction.Id, userId);
            await EnsureNoPortfolioAccountsAsync(userId, transaction.AccountId, transaction.ToAccountId);

            bool hasSaleTag = transaction.Tags != null &&
                (transaction.Tags.Contains("asset_sale", StringComparison.OrdinalIgnoreCase) ||
                 transaction.Tags.Contains("asset_liquidation", StringComparison.OrdinalIgnoreCase));

            AccountAssetTransaction? linkedSaleTx = null;
            if (_assetTxRepo != null)
            {
                linkedSaleTx = await _assetTxRepo.GetAsync(
                    a => a.LinkedWalletTransactionId == id && a.UserId == userId && !a.IsDeleted,
                    isTracking: true
                );
            }

            if (hasSaleTag || (linkedSaleTx != null && linkedSaleTx.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase)))
            {
                if (_assetTxRepo == null)
                    throw new InvalidOperationException("Cannot delete an asset sale transaction because the asset transaction repository is unavailable.");

                if (linkedSaleTx == null || !linkedSaleTx.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Linked asset sale record not found. Cannot delete this sale proceeds transaction independently.");

                var assetAcc = await _accountRepository.GetAsync(
                    a => a.Id == linkedSaleTx.AccountId && a.UserId == userId && !a.IsDeleted,
                    isTracking: true
                );
                if (assetAcc == null)
                    throw new InvalidOperationException("Linked asset account not found. Cannot undo asset sale.");

                Account? finAcc = null;
                decimal? origFinBalance = null;
                if (transaction.AccountId.HasValue)
                {
                    finAcc = await _accountRepository.GetAsync(
                        a => a.Id == transaction.AccountId.Value && a.UserId == userId && !a.IsDeleted,
                        isTracking: true
                    );
                }

                var origAssetStatus = assetAcc.Status;
                var origSoldDate = assetAcc.SoldDate;
                var origSoldPrice = assetAcc.SoldPrice;
                var origArchivedAt = assetAcc.ArchivedAt;
                var origAssetBalance = assetAcc.Balance;

                var dbTx = await _accountRepository.BeginTransactionAsync();
                try
                {
                    if (finAcc != null)
                    {
                        origFinBalance = finAcc.Balance;
                        var reversalAmount = linkedSaleTx.FinancialAccountAmount ?? transaction.Amount;
                        if (transaction.Type.Equals("Deposit", StringComparison.OrdinalIgnoreCase) ||
                            transaction.Type.Equals("Income", StringComparison.OrdinalIgnoreCase))
                        {
                            finAcc.Balance -= reversalAmount;
                        }
                        else if (transaction.Type.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase) ||
                                 transaction.Type.Equals("Expense", StringComparison.OrdinalIgnoreCase))
                        {
                            finAcc.Balance += reversalAmount;
                        }
                        await _accountRepository.UpdateAsync(finAcc);
                    }

                    transaction.IsDeleted = true;
                    transaction.UpdatedAt = DateTime.UtcNow;
                    await _transactionRepository.UpdateAsync(transaction);
                    await _transactionRepository.SaveAsync();

                    linkedSaleTx.IsDeleted = true;
                    linkedSaleTx.UpdatedAt = DateTime.UtcNow;
                    await _assetTxRepo.UpdateAsync(linkedSaleTx);

                    int? deletedLinkedValuationId = null;
                    if (linkedSaleTx.LinkedAssetTransactionId.HasValue &&
                        (linkedSaleTx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                         linkedSaleTx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)))
                    {
                        var linkedValTx = await _assetTxRepo.GetAsync(
                            t => t.Id == linkedSaleTx.LinkedAssetTransactionId.Value && t.AccountId == assetAcc.Id && t.UserId == userId && !t.IsDeleted,
                            isTracking: true
                        );
                        if (linkedValTx != null && linkedValTx.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase))
                        {
                            linkedValTx.IsDeleted = true;
                            linkedValTx.UpdatedAt = DateTime.UtcNow;
                            deletedLinkedValuationId = linkedValTx.Id;
                            await _assetTxRepo.UpdateAsync(linkedValTx);
                        }
                    }
                    await _assetTxRepo.SaveAsync();

                    var remainingTxs = await _assetTxRepo.GetAllAsync(
                        filter: t => t.AccountId == assetAcc.Id && t.UserId == userId && !t.IsDeleted && t.Id != linkedSaleTx.Id && (!deletedLinkedValuationId.HasValue || t.Id != deletedLinkedValuationId.Value),
                        orderBy: q => q.OrderBy(t => t.CreatedAt).ThenBy(t => t.Id),
                        isTracking: false
                    );

                    var otherActiveSale = remainingTxs?
                        .Where(t => t.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                        .OrderByDescending(t => t.TransactionDate)
                        .ThenByDescending(t => t.Id)
                        .FirstOrDefault();

                    if (otherActiveSale != null)
                    {
                        assetAcc.Balance = 0;
                        assetAcc.Status = "sold";
                        assetAcc.SoldDate = otherActiveSale.TransactionDate;
                        assetAcc.SoldPrice = otherActiveSale.Amount;
                        assetAcc.ArchivedAt ??= DateTime.UtcNow;
                    }
                    else
                    {
                        assetAcc.Status = "active";
                        assetAcc.SoldDate = null;
                        assetAcc.SoldPrice = null;
                        assetAcc.ArchivedAt = null;
                        if (!string.IsNullOrEmpty(assetAcc.Note) && assetAcc.Note.Contains("[Sold / تم البيع]"))
                        {
                            assetAcc.Note = assetAcc.Note.Replace("[Sold / تم البيع]", "").Trim();
                        }

                        var latestValuation = remainingTxs?
                            .Where(t => t.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase))
                            .OrderByDescending(t => t.CreatedAt)
                            .ThenByDescending(t => t.Id)
                            .FirstOrDefault();

                        decimal currentVal;
                        if (latestValuation != null)
                        {
                            currentVal = latestValuation.Amount;
                            assetAcc.LastValuationDate = latestValuation.TransactionDate;

                            var subsequentTxs = remainingTxs!
                                .Where(t => t.CreatedAt > latestValuation.CreatedAt ||
                                            (t.CreatedAt == latestValuation.CreatedAt && t.Id > latestValuation.Id))
                                .OrderBy(t => t.CreatedAt)
                                .ThenBy(t => t.Id);

                            foreach (var subTx in subsequentTxs)
                            {
                                if ((subTx.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) && assetAcc.PropertyCategory == "fund") ||
                                    (subTx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && subTx.AdjustsMarketValue))
                                {
                                    currentVal += subTx.Amount;
                                }
                                else if ((subTx.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase) && assetAcc.PropertyCategory == "fund") ||
                                         (subTx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase) && subTx.AdjustsMarketValue))
                                {
                                    currentVal = Math.Max(0, currentVal - subTx.Amount);
                                }
                            }
                        }
                        else if (linkedSaleTx.OldValue.HasValue)
                        {
                            currentVal = linkedSaleTx.OldValue.Value;
                            assetAcc.LastValuationDate = assetAcc.PurchaseDate ?? assetAcc.CreatedAt;
                        }
                        else
                        {
                            currentVal = (assetAcc.HasExplicitPurchasePrice ? assetAcc.PurchasePrice : null) ?? assetAcc.InitialBalance;
                            assetAcc.LastValuationDate = assetAcc.PurchaseDate ?? assetAcc.CreatedAt;

                            if (remainingTxs != null)
                            {
                                foreach (var remTx in remainingTxs)
                                {
                                    if ((remTx.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) && assetAcc.PropertyCategory == "fund") ||
                                        (remTx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && remTx.AdjustsMarketValue))
                                    {
                                        currentVal += remTx.Amount;
                                    }
                                    else if ((remTx.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase) && assetAcc.PropertyCategory == "fund") ||
                                             (remTx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase) && remTx.AdjustsMarketValue))
                                    {
                                        currentVal = Math.Max(0, currentVal - remTx.Amount);
                                    }
                                }
                            }
                        }

                        assetAcc.Balance = currentVal;
                    }

                    if (remainingTxs != null)
                    {
                        var cat = assetAcc.PropertyCategory?.ToLowerInvariant();
                        if (cat == "fund")
                        {
                            var baseCap = (assetAcc.HasExplicitPurchasePrice ? assetAcc.PurchasePrice : null) ?? 0m;
                            var topUps = remainingTxs.Where(t => t.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) && !t.IsInitialFunding).Sum(t => t.Amount);
                            var withdraws = remainingTxs.Where(t => t.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
                            assetAcc.TotalInvestedAmount = (assetAcc.HasExplicitPurchasePrice || topUps > 0)
                                ? Math.Max(0, baseCap + topUps - withdraws)
                                : null;
                        }
                        else if (cat is "car" or "apartment" or "business" or "other" or "somethingelse")
                        {
                            var baseCap = (assetAcc.HasExplicitPurchasePrice ? assetAcc.PurchasePrice : null) ?? 0m;
                            var addCap = remainingTxs.Where(t => t.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && !t.IsInitialFunding).Sum(t => t.Amount);
                            var withCap = remainingTxs.Where(t => t.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
                            assetAcc.TotalInvestedAmount = (assetAcc.HasExplicitPurchasePrice || addCap > 0)
                                ? Math.Max(0, baseCap + addCap - withCap)
                                : null;

                            var latestVal = remainingTxs
                                .Where(t => t.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase))
                                .OrderByDescending(t => t.CreatedAt)
                                .ThenByDescending(t => t.Id)
                                .FirstOrDefault();
                            var postValTxs = latestVal != null
                                ? remainingTxs.Where(t => t.CreatedAt > latestVal.CreatedAt ||
                                                          (t.CreatedAt == latestVal.CreatedAt && t.Id > latestVal.Id))
                                : remainingTxs;
                            var pendingDelta = 0m;
                            foreach (var capTx in postValTxs)
                            {
                                if (capTx.IsInitialFunding || capTx.AdjustsMarketValue) continue;
                                if (capTx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase))
                                    pendingDelta += capTx.Amount;
                                else if (capTx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase))
                                    pendingDelta -= capTx.Amount;
                            }
                            assetAcc.PendingCapitalAdjustment = pendingDelta;
                        }
                    }

                    assetAcc.UpdatedAt = DateTime.UtcNow;
                    await _accountRepository.UpdateAsync(assetAcc);
                    await _accountRepository.SaveAsync();

                    if (dbTx != null)
                    {
                        await _accountRepository.CommitTransactionAsync();
                        await dbTx.DisposeAsync();
                    }
                    return true;
                }
                catch
                {
                    assetAcc.Status = origAssetStatus;
                    assetAcc.SoldDate = origSoldDate;
                    assetAcc.SoldPrice = origSoldPrice;
                    assetAcc.ArchivedAt = origArchivedAt;
                    assetAcc.Balance = origAssetBalance;
                    if (finAcc != null && origFinBalance.HasValue)
                    {
                        finAcc.Balance = origFinBalance.Value;
                    }
                    if (dbTx != null)
                    {
                        await _accountRepository.RollbackTransactionAsync();
                        await dbTx.DisposeAsync();
                    }
                    throw;
                }
            }

            await ExecuteInAccountTransactionAsync(async () =>
            {
                // Revert balance impact for standard transactions
                if (transaction.AccountId.HasValue)
                {
                    var account = await _accountRepository.GetAsync(a => a.Id == transaction.AccountId.Value && a.UserId == userId, isTracking: true);
                    if (account != null)
                    {
                        await ApplyTransactionBalanceImpactAsync(
                            userId,
                            account,
                            transaction.Type,
                            transaction.Amount,
                            transaction.TransferFee,
                            transaction.ToAccountId,
                            sign: -1,
                            exchangeRate: transaction.ExchangeRate,
                            explicitDestinationAmount: transaction.DestinationAmount);
                        await _accountRepository.UpdateAsync(account);
                    }
                }

                if (SpendingAccountingRules.HasExactTag(transaction.Tags, "opening_balance"))
                {
                    var openingAccountId = transaction.ToAccountId ?? transaction.AccountId;
                    if (openingAccountId.HasValue)
                    {
                        var openingAccount = await _accountRepository.GetAsync(
                            a => a.Id == openingAccountId.Value && a.UserId == userId,
                            isTracking: true);
                        if (openingAccount != null)
                        {
                            openingAccount.InitialBalance = 0m;
                            await _accountRepository.UpdateAsync(openingAccount);
                        }
                    }
                }

                transaction.IsDeleted = true;
                transaction.UpdatedAt = DateTime.UtcNow;

                await _transactionRepository.UpdateAsync(transaction);
                await _transactionRepository.SaveAsync();
                await ReconcileAffectedCreditCardsAsync(userId, transaction.AccountId, transaction.ToAccountId);

                if (_assetTxRepo != null &&
                    transaction.Tags != null &&
                    (transaction.Tags.Contains("asset_income", StringComparison.OrdinalIgnoreCase) ||
                     transaction.Tags.Contains("asset_expense", StringComparison.OrdinalIgnoreCase)))
                {
                    var linkedAssetTx = await _assetTxRepo.GetAsync(
                        a => a.LinkedWalletTransactionId == id && a.UserId == userId && !a.IsDeleted,
                        isTracking: true
                    );
                    if (linkedAssetTx != null)
                    {
                        linkedAssetTx.IsDeleted = true;
                        linkedAssetTx.UpdatedAt = DateTime.UtcNow;
                        await _assetTxRepo.UpdateAsync(linkedAssetTx);
                        await _assetTxRepo.SaveAsync();
                    }
                }
            });

            return true;
        }

        public async Task<object> GetSummaryAsync(string userId, DateTime? fromDate, DateTime? toDate, int? accountId = null)
        {
            Expression<Func<WalletTransaction, bool>> predicate = t =>
                t.UserId == userId && !t.IsDeleted;

            if (accountId.HasValue)
            {
                var accId = accountId.Value;
                predicate = predicate.AndAlso(t => t.AccountId == accId || t.ToAccountId == accId);
            }

            if (fromDate.HasValue)
                predicate = predicate.AndAlso(t => t.TransactionDate >= fromDate.Value);
            if (toDate.HasValue)
                predicate = predicate.AndAlso(t => t.TransactionDate <= toDate.Value);

            var transactions = await _transactionRepository.GetAllAsync(
                filter: predicate,
                includeProperties: "Category",
                isTracking: false
            );

            var unconvertedCurrencies = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            // Key: CategoryId (0 = uncategorized "Other", -1 = "Transfer Fees")
            var expenseGrossByCat = new Dictionary<int, (string NameAr, string NameEn, decimal Gross, int Count)>();
            var expenseRefundByCat = new Dictionary<int, (string NameAr, string NameEn, decimal Refund, int Count)>();
            var incomeByCat = new Dictionary<int, (string NameAr, string NameEn, decimal Total, int Count)>();

            decimal totalIncome = 0m;
            int countedTransactionCount = 0;

            foreach (var t in transactions)
            {
                if (SpendingAccountingRules.IsExcludedFromSpending(t))
                {
                    continue;
                }

                var isTransfer = SpendingAccountingRules.IsTransfer(t);
                var isExpense = SpendingAccountingRules.IsExpense(t);
                var isRefund = SpendingAccountingRules.IsRefund(t);
                var isPureIncome = SpendingAccountingRules.IsDepositOrIncome(t) && !isRefund;

                var isRelevantExpenseOrTransferFee = isExpense || isRefund || (isTransfer && t.TransferFee > 0m);
                if (!isRelevantExpenseOrTransferFee && !isPureIncome)
                {
                    continue;
                }

                if (!SpendingAccountingRules.TryResolveBaseRate(t, out var conversionRate))
                {
                    unconvertedCurrencies.Add(t.Currency.Trim().ToUpperInvariant());
                    continue;
                }

                countedTransactionCount++;

                if (isTransfer)
                {
                    // Transfer fee is paid by the source account (t.AccountId).
                    // Do not attribute it to the destination account when filtering by accountId.
                    if (t.TransferFee > 0m && (!accountId.HasValue || t.AccountId == accountId.Value))
                    {
                        var feeInBase = SpendingAccountingRules.RoundBase(t.TransferFee * conversionRate);
                        const int transferFeeCatId = -1;
                        var prev = expenseGrossByCat.TryGetValue(transferFeeCatId, out var existingFee)
                            ? existingFee
                            : (NameAr: "رسوم تحويل", NameEn: "Transfer Fees", Gross: 0m, Count: 0);
                        expenseGrossByCat[transferFeeCatId] = (prev.NameAr, prev.NameEn, prev.Gross + feeInBase, prev.Count + 1);
                    }
                    continue;
                }

                if (isExpense)
                {
                    var catId = t.CategoryId ?? 0;
                    var nameAr = t.Category?.NameAr ?? "أخرى";
                    var nameEn = t.Category?.NameEn ?? "Other";
                    var amountInBase = SpendingAccountingRules.RoundBase((t.Amount + Math.Max(0m, t.TransferFee)) * conversionRate);
                    var prev = expenseGrossByCat.TryGetValue(catId, out var existingExp)
                        ? existingExp
                        : (NameAr: nameAr, NameEn: nameEn, Gross: 0m, Count: 0);
                    expenseGrossByCat[catId] = (prev.NameAr, prev.NameEn, prev.Gross + amountInBase, prev.Count + 1);
                }
                else if (isRefund)
                {
                    var catId = t.CategoryId ?? 0;
                    var nameAr = t.Category?.NameAr ?? "أخرى";
                    var nameEn = t.Category?.NameEn ?? "Other";
                    var refundInBase = SpendingAccountingRules.RoundBase(t.Amount * conversionRate);
                    var prev = expenseRefundByCat.TryGetValue(catId, out var existingRef)
                        ? existingRef
                        : (NameAr: nameAr, NameEn: nameEn, Refund: 0m, Count: 0);
                    expenseRefundByCat[catId] = (prev.NameAr, prev.NameEn, prev.Refund + refundInBase, prev.Count + 1);
                }
                else if (isPureIncome)
                {
                    var catId = t.CategoryId ?? 0;
                    var nameAr = t.Category?.NameAr ?? "أخرى";
                    var nameEn = t.Category?.NameEn ?? "Other";
                    var incomeInBase = SpendingAccountingRules.RoundBase(t.Amount * conversionRate);
                    totalIncome += incomeInBase;
                    var prev = incomeByCat.TryGetValue(catId, out var existingInc)
                        ? existingInc
                        : (NameAr: nameAr, NameEn: nameEn, Total: 0m, Count: 0);
                    incomeByCat[catId] = (prev.NameAr, prev.NameEn, prev.Total + incomeInBase, prev.Count + 1);
                }
            }

            var expensesByCategory = expenseGrossByCat
                .Select(kvp =>
                {
                    var refund = expenseRefundByCat.TryGetValue(kvp.Key, out var r) ? r.Refund : 0m;
                    var refundCount = expenseRefundByCat.TryGetValue(kvp.Key, out var rc) ? rc.Count : 0;
                    var net = Math.Max(0m, kvp.Value.Gross - refund);
                    return new
                    {
                        CategoryId = kvp.Key,
                        CategoryNameAr = kvp.Value.NameAr,
                        CategoryNameEn = kvp.Value.NameEn,
                        Total = net,
                        GrossTotal = kvp.Value.Gross,
                        RefundTotal = refund,
                        Count = kvp.Value.Count + refundCount
                    };
                })
                .Where(c => c.Total > 0m)
                .OrderByDescending(c => c.Total)
                .ToList();

            var incomeByCategory = incomeByCat
                .Select(kvp => new
                {
                    CategoryId = kvp.Key,
                    CategoryNameAr = kvp.Value.NameAr,
                    CategoryNameEn = kvp.Value.NameEn,
                    Total = kvp.Value.Total,
                    Count = kvp.Value.Count
                })
                .OrderByDescending(c => c.Total)
                .ToList();

            var totalExpenses = expensesByCategory.Sum(c => c.Total);

            return new
            {
                TotalIncome = totalIncome,
                TotalExpenses = totalExpenses,
                NetSavings = totalIncome - totalExpenses,
                ExpensesByCategory = expensesByCategory,
                IncomeByCategory = incomeByCategory,
                TransactionCount = countedTransactionCount,
                BaseCurrency = "EGP",
                ConversionStatus = unconvertedCurrencies.Count > 0 ? "partial" : "complete",
                UnconvertedCurrencies = unconvertedCurrencies.OrderBy(c => c).ToList()
            };
        }

        private static bool IsType(string? actual, string expected) =>
            string.Equals(actual, expected, StringComparison.OrdinalIgnoreCase);

        private static string GenerateTitle(string type, Category? category)
        {
            if (category == null)
                return (type == "Deposit" || type == "Income") ? "دخل عام" : "مصروف عام";

            return !string.IsNullOrEmpty(category.NameAr) ? category.NameAr : category.NameEn;
        }

        private static WalletTransactionDto MapToDto(WalletTransaction entity)
        {
            return new WalletTransactionDto
            {
                Id = entity.Id,
                UserId = entity.UserId,
                AccountId = entity.AccountId,
                AccountName = entity.Account?.Name,
                ToAccountId = entity.ToAccountId,
                ToAccountName = entity.ToAccount?.Name,
                Title = entity.Title,
                Description = entity.Description,
                Amount = entity.Amount,
                TransferFee = entity.TransferFee,
                Currency = entity.Currency,
                ExchangeRate = entity.ExchangeRate,
                DestinationAmount = entity.DestinationAmount,
                Type = entity.Type,
                CategoryId = entity.CategoryId,
                CategoryNameAr = entity.Category?.NameAr,
                CategoryNameEn = entity.Category?.NameEn,
                ReceiptImageUrl = entity.ReceiptImageUrl,
                RecurringBillId = entity.RecurringBillId,
                IsRecurring = entity.IsRecurring,
                RecurringInterval = entity.RecurringInterval,
                RecurringEndDate = entity.RecurringEndDate,
                Tags = entity.Tags,
                TransactionDate = entity.TransactionDate,
                CreatedAt = entity.CreatedAt,
                UpdatedAt = entity.UpdatedAt
            };
        }

        private static bool IsCreditCardAccount(Account? account) =>
            account != null && string.Equals(account.Type, "credit_card", StringComparison.OrdinalIgnoreCase);

        private async Task ReconcileAffectedCreditCardsAsync(string userId, params int?[] accountIds)
        {
            if (_ccReconciler == null) return;
            foreach (var id in accountIds.Where(x => x.HasValue).Select(x => x!.Value).Distinct())
            {
                await _ccReconciler.ReconcileAsync(userId, id);
            }
        }

        private static decimal CalculateNextBalance(Account account, decimal standardDelta)
        {
            return account.Balance + (IsCreditCardAccount(account) ? -standardDelta : standardDelta);
        }

        private async Task ExecuteInAccountTransactionAsync(Func<Task> action)
        {
            var dbTx = await _accountRepository.BeginTransactionAsync();
            try
            {
                await action();
                if (dbTx != null)
                {
                    await _accountRepository.CommitTransactionAsync();
                }
            }
            catch
            {
                if (dbTx != null)
                {
                    await _accountRepository.RollbackTransactionAsync();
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

        private async Task<(decimal TotalBalance, string ConversionStatus, List<string> UnconvertedCurrencies, Dictionary<string, decimal> BalancesByCurrency)> ComputeSpendableBalanceSummaryAsync(
            IEnumerable<Account> financialAccounts,
            string baseCurrency = "EGP")
        {
            var byCurrency = new Dictionary<string, decimal>(StringComparer.OrdinalIgnoreCase);
            foreach (var acc in financialAccounts.Where(a => !IsCreditCardAccount(a)))
            {
                var curr = string.IsNullOrWhiteSpace(acc.Currency)
                    ? baseCurrency
                    : acc.Currency.Trim().ToUpperInvariant();
                byCurrency[curr] = byCurrency.TryGetValue(curr, out var existing)
                    ? existing + acc.Balance
                    : acc.Balance;
            }

            decimal total = 0m;
            var unconverted = new List<string>();

            foreach (var kvp in byCurrency)
            {
                if (string.Equals(kvp.Key, baseCurrency, StringComparison.OrdinalIgnoreCase))
                {
                    total += kvp.Value;
                }
                else
                {
                    var rate = _metalsService != null
                        ? await _metalsService.GetExchangeRateAsync(kvp.Key, baseCurrency)
                        : null;
                    if (rate.HasValue && rate.Value > 0m)
                    {
                        total += Math.Round(kvp.Value * rate.Value, 2);
                    }
                    else
                    {
                        unconverted.Add(kvp.Key);
                    }
                }
            }

            return (
                total,
                unconverted.Count == 0 ? "complete" : "partial",
                unconverted,
                byCurrency);
        }

        private static void EnsureCreditCardDebtValid(Account account, decimal nextBalance)
        {
            if (IsCreditCardAccount(account) && nextBalance < 0m)
            {
                throw new InvalidOperationException(
                    $"Credit card repayment exceeds current debt ({account.Balance:0.##} {account.Currency}).");
            }
        }

        /// <summary>
        /// Applies a standard-account signed delta (+ for inflow/asset increase, - for outflow/asset decrease).
        /// For credit_card accounts, Balance stores positive debt owed, so the sign is inverted.
        /// </summary>
        private static void ApplyStandardBalanceDelta(Account account, decimal standardDelta)
        {
            var nextBalance = CalculateNextBalance(account, standardDelta);
            EnsureCreditCardDebtValid(account, nextBalance);
            if (IsCreditCardAccount(account) && standardDelta < 0m &&
                account.CreditLimit.HasValue && nextBalance > account.CreditLimit.Value)
            {
                throw new InvalidOperationException(
                    $"Credit card purchase exceeds available credit ({Math.Max(0m, account.CreditLimit.Value - account.Balance):0.##} {account.Currency}).");
            }
            account.Balance = nextBalance;
        }

        private static decimal ResolveTransferDestinationAmount(
            Account source,
            Account destination,
            decimal sourceAmount,
            decimal exchangeRate,
            decimal? explicitDestinationAmount = null)
        {
            if (explicitDestinationAmount.HasValue && explicitDestinationAmount.Value > 0m)
            {
                return explicitDestinationAmount.Value;
            }
            if (string.Equals(source.Currency, destination.Currency, StringComparison.OrdinalIgnoreCase) ||
                exchangeRate <= 0m)
            {
                return sourceAmount;
            }
            return Math.Round(sourceAmount / exchangeRate, 2);
        }

        private async Task ApplyTransactionBalanceImpactAsync(
            string userId,
            Account account,
            string type,
            decimal amount,
            decimal transferFee,
            int? toAccountId,
            int sign,
            decimal exchangeRate = 1.0m,
            decimal? explicitDestinationAmount = null)
        {
            if (type.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase) || type.Equals("Expense", StringComparison.OrdinalIgnoreCase))
            {
                ApplyStandardBalanceDelta(account, -sign * (amount + transferFee));
            }
            else if (type.Equals("Deposit", StringComparison.OrdinalIgnoreCase) || type.Equals("Income", StringComparison.OrdinalIgnoreCase))
            {
                ApplyStandardBalanceDelta(account, sign * amount);
            }
            else if (type.Equals("Transfer", StringComparison.OrdinalIgnoreCase))
            {
                var nextFromBalance = CalculateNextBalance(account, -sign * (amount + transferFee));
                EnsureCreditCardDebtValid(account, nextFromBalance);
                if (sign > 0 && !IsCreditCardAccount(account) && nextFromBalance < 0m)
                    throw new InvalidOperationException($"Insufficient balance in {account.Name} for this transfer.");
                if (sign > 0 && IsCreditCardAccount(account) && account.CreditLimit.HasValue &&
                    nextFromBalance > account.CreditLimit.Value)
                    throw new InvalidOperationException($"Credit card transfer exceeds available credit in {account.Name}.");

                Account? toAccount = null;
                decimal? nextToBalance = null;
                if (toAccountId.HasValue)
                {
                    toAccount = await _accountRepository.GetAsync(a => a.Id == toAccountId.Value && a.UserId == userId, isTracking: true);
                    if (toAccount != null)
                    {
                        var destAmount = ResolveTransferDestinationAmount(
                            account,
                            toAccount,
                            amount,
                            exchangeRate,
                            explicitDestinationAmount);
                        nextToBalance = CalculateNextBalance(toAccount, sign * destAmount);
                        EnsureCreditCardDebtValid(toAccount, nextToBalance.Value);
                    }
                }

                account.Balance = nextFromBalance;
                if (toAccount != null && nextToBalance.HasValue)
                {
                    toAccount.Balance = nextToBalance.Value;
                    await _accountRepository.UpdateAsync(toAccount);
                }
            }
        }
    }

    public static class PredicateBuilder
    {
        public static Expression<Func<T, bool>> AndAlso<T>(
            this Expression<Func<T, bool>> expr1,
            Expression<Func<T, bool>> expr2)
        {
            var parameter = Expression.Parameter(typeof(T));
            var leftVisitor = new ReplaceExpressionVisitor(expr1.Parameters[0], parameter);
            var left = leftVisitor.Visit(expr1.Body);
            var rightVisitor = new ReplaceExpressionVisitor(expr2.Parameters[0], parameter);
            var right = rightVisitor.Visit(expr2.Body);

            return Expression.Lambda<Func<T, bool>>(
                Expression.AndAlso(left!, right!), parameter);
        }

        private class ReplaceExpressionVisitor : ExpressionVisitor
        {
            private readonly Expression _oldValue;
            private readonly Expression _newValue;

            public ReplaceExpressionVisitor(Expression oldValue, Expression newValue)
            {
                _oldValue = oldValue;
                _newValue = newValue;
            }

            public override Expression? Visit(Expression? node)
            {
                return node == _oldValue ? _newValue : base.Visit(node);
            }
        }
    }
}
