using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class RecurringIncomeService : IRecurringIncomeService
    {
        private static readonly SemaphoreSlim AutoPayoutLock = new(1, 1);

        private readonly IRepository<RecurringIncomeSource> _sourceRepo;
        private readonly IRepository<RecurringIncomePayout> _payoutRepo;
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<Category> _categoryRepo;
        private readonly IRepository<WalletTransaction> _txRepo;
        private readonly IExchangeRateService? _exchangeRateService;
        private readonly ILogger<RecurringIncomeService> _logger;

        public RecurringIncomeService(
            IRepository<RecurringIncomeSource> sourceRepo,
            IRepository<RecurringIncomePayout> payoutRepo,
            IRepository<Account> accountRepo,
            IRepository<Category> categoryRepo,
            IRepository<WalletTransaction> txRepo,
            ILogger<RecurringIncomeService> logger,
            IExchangeRateService? exchangeRateService = null)
        {
            _sourceRepo = sourceRepo;
            _payoutRepo = payoutRepo;
            _accountRepo = accountRepo;
            _categoryRepo = categoryRepo;
            _txRepo = txRepo;
            _logger = logger;
            _exchangeRateService = exchangeRateService;
        }

        public async Task<RecurringIncomeOverviewDto> GetOverviewAsync(
            string userId,
            int? accountId = null,
            int? month = null,
            int? year = null)
        {
            var now = DateTime.UtcNow;
            var targetYear = year ?? now.Year;
            var targetMonth = month ?? now.Month;
            var cycleStart = new DateTime(targetYear, targetMonth, 1, 0, 0, 0, DateTimeKind.Utc);
            var cycleEnd = cycleStart.AddMonths(1).AddTicks(-1);

            var sources = (await _sourceRepo.GetAllAsync(
                filter: s => s.UserId == userId && !s.IsDeleted && (!accountId.HasValue || s.DepositAccountId == accountId.Value),
                includeProperties: "Category,DepositAccount",
                isTracking: false)).ToList();

            var sourceIds = sources.Select(s => s.Id).ToHashSet();
            var payouts = sourceIds.Count > 0
                ? (await _payoutRepo.GetAllAsync(
                    filter: p => p.UserId == userId && !p.IsDeleted && sourceIds.Contains(p.RecurringIncomeSourceId),
                    isTracking: false)).ToList()
                : new List<RecurringIncomePayout>();

            var payoutsBySource = payouts
                .GroupBy(p => p.RecurringIncomeSourceId)
                .ToDictionary(g => g.Key, g => g.OrderByDescending(p => p.RecordedDate).ThenByDescending(p => p.Id).ToList());

            var cycleTxs = (await _txRepo.GetAllAsync(
                filter: t => t.UserId == userId && !t.IsDeleted
                    && t.TransactionDate >= cycleStart && t.TransactionDate <= cycleEnd
                    && (!accountId.HasValue || t.AccountId == accountId.Value),
                includeProperties: "Category",
                isTracking: false)).ToList();

            decimal spentThisCycle = 0m;
            decimal receivedThisCycle = 0m;
            foreach (var t in cycleTxs)
            {
                if (SpendingAccountingRules.IsExcludedFromSpending(t)) continue;
                if (!SpendingAccountingRules.TryResolveBaseRate(t, out var baseRate)) continue;

                if (SpendingAccountingRules.IsTransfer(t))
                {
                    if (t.TransferFee > 0m && (!accountId.HasValue || t.AccountId == accountId.Value))
                    {
                        spentThisCycle += SpendingAccountingRules.RoundBase(t.TransferFee * baseRate);
                    }
                    continue;
                }

                if (SpendingAccountingRules.IsExpense(t))
                {
                    spentThisCycle += SpendingAccountingRules.RoundBase((t.Amount + Math.Max(0m, t.TransferFee)) * baseRate);
                }
                else if (SpendingAccountingRules.IsRefundOnExpenseCategory(t))
                {
                    spentThisCycle = Math.Max(0m, spentThisCycle - SpendingAccountingRules.RoundBase(t.Amount * baseRate));
                }
                else if (SpendingAccountingRules.IsDepositOrIncome(t))
                {
                    receivedThisCycle += SpendingAccountingRules.RoundBase(t.Amount * baseRate);
                }
            }

            Dictionary<string, decimal>? liveRates = null;
            var hasForeignSources = sources.Any(s => s.IsActive && !string.Equals(s.Currency, "EGP", StringComparison.OrdinalIgnoreCase));
            if (hasForeignSources && _exchangeRateService != null)
            {
                try { liveRates = await _exchangeRateService.FetchLiveRatesAgainstEgpAsync(); }
                catch { liveRates = null; }
            }

            decimal expectedEachMonth = 0m;
            var sourceDtos = new List<RecurringIncomeSourceDto>();
            foreach (var s in sources.OrderByDescending(x => x.IsActive).ThenBy(x => x.NextExpectedDate))
            {
                var srcPayouts = payoutsBySource.TryGetValue(s.Id, out var list) ? list : new List<RecurringIncomePayout>();
                var last = srcPayouts.FirstOrDefault();

                if (s.IsActive)
                {
                    var monthlyEq = RecurringIncomeSchedule.ToMonthlyEquivalent(s.ExpectedAmount, s.Frequency, s.CustomInterval, s.CustomUnit);
                    if (string.Equals(s.Currency, "EGP", StringComparison.OrdinalIgnoreCase))
                    {
                        expectedEachMonth += monthlyEq;
                    }
                    else if (liveRates != null && liveRates.TryGetValue(s.Currency.ToUpperInvariant(), out var rate) && rate > 0m)
                    {
                        expectedEachMonth += SpendingAccountingRules.RoundBase(monthlyEq * rate);
                    }
                }

                sourceDtos.Add(MapSourceDto(s, srcPayouts, last));
            }

            // Count legacy WalletTransactions marked with RecurringInterval that are not linked to RecurringIncomeSource
            var legacyCount = (await _txRepo.GetAllAsync(
                filter: t => t.UserId == userId && !t.IsDeleted
                    && !string.IsNullOrEmpty(t.RecurringInterval)
                    && (t.Type == "Deposit" || t.Type == "Income")
                    && (t.Tags == null || !t.Tags.Contains("recurring_income:"))
                    && (!accountId.HasValue || t.AccountId == accountId.Value),
                isTracking: false)).Count();

            return new RecurringIncomeOverviewDto
            {
                ExpectedEachMonth = SpendingAccountingRules.RoundBase(expectedEachMonth),
                ReceivedThisCycle = SpendingAccountingRules.RoundBase(receivedThisCycle),
                SpentThisCycle = SpendingAccountingRules.RoundBase(spentThisCycle),
                BaseCurrency = "EGP",
                LegacyRecurringCount = legacyCount,
                Sources = sourceDtos
            };
        }

        public async Task<RecurringIncomeSourceDto> CreateSourceAsync(string userId, CreateRecurringIncomeDto dto)
        {
            var name = (dto.Name ?? string.Empty).Trim();
            if (string.IsNullOrWhiteSpace(name))
                throw new ArgumentException("Income source name is required.");
            if (dto.ExpectedAmount <= 0m)
                throw new ArgumentException("Expected amount must be greater than zero.");

            var frequency = RecurringIncomeSchedule.NormalizeFrequency(dto.Frequency);
            var (customInterval, customUnit) = RecurringIncomeSchedule.ValidateCustom(frequency, dto.CustomInterval, dto.CustomUnit);
            var recordingMode = NormalizeRecordingMode(dto.RecordingMode);
            var currency = NormalizeCurrency(dto.Currency);

            var depositAccount = await ValidateDepositAccountAsync(userId, dto.DepositAccountId);
            await ValidateIncomeCategoryAsync(userId, dto.CategoryId);

            var nextExpected = RecurringIncomeSchedule.NormalizeCalendarDate(dto.NextExpectedDate);

            var source = new RecurringIncomeSource
            {
                UserId = userId,
                Name = name,
                IconCode = dto.IconCode,
                ExpectedAmount = dto.ExpectedAmount,
                Currency = currency,
                CategoryId = dto.CategoryId,
                DepositAccountId = depositAccount.Id,
                Frequency = frequency,
                CustomInterval = customInterval,
                CustomUnit = customUnit,
                NextExpectedDate = nextExpected,
                AnchorDay = nextExpected.Day,
                RecordingMode = recordingMode,
                Notes = string.IsNullOrWhiteSpace(dto.Notes) ? null : dto.Notes.Trim(),
                IsActive = true,
                CreatedAt = DateTime.UtcNow
            };

            await _sourceRepo.CreateAsync(source);
            await _sourceRepo.SaveAsync();

            var payouts = new List<RecurringIncomePayout>();
            if (dto.RecordTodayPayment)
            {
                var payAmount = dto.TodayPaymentAmount ?? dto.ExpectedAmount;
                if (payAmount <= 0m)
                    throw new ArgumentException("Payment amount must be greater than zero.");

                var payout = await RecordPayoutInternalAsync(
                    source: source,
                    depositAccount: depositAccount,
                    actualAmount: payAmount,
                    paymentDate: dto.TodayPaymentDate ?? DateTime.UtcNow,
                    scheduledDate: nextExpected,
                    explicitExchangeRate: dto.ExchangeRate,
                    notes: source.Notes,
                    recordingType: "manual",
                    advanceNextExpected: nextExpected <= RecurringIncomeSchedule.NormalizeCalendarDate(DateTime.UtcNow));

                payouts.Add(payout);
            }

            // Reload navigation properties for DTO
            var reloaded = await _sourceRepo.GetAsync(
                s => s.Id == source.Id && s.UserId == userId,
                includeProperties: "Category,DepositAccount",
                isTracking: false) ?? source;

            return MapSourceDto(reloaded, payouts, payouts.FirstOrDefault());
        }

        public async Task<RecurringIncomeSourceDto> UpdateSourceAsync(string userId, int id, UpdateRecurringIncomeDto dto)
        {
            var source = await _sourceRepo.GetAsync(
                s => s.Id == id && s.UserId == userId && !s.IsDeleted,
                isTracking: true) ?? throw new KeyNotFoundException("Recurring income source not found.");

            var name = (dto.Name ?? string.Empty).Trim();
            if (string.IsNullOrWhiteSpace(name))
                throw new ArgumentException("Income source name is required.");
            if (dto.ExpectedAmount <= 0m)
                throw new ArgumentException("Expected amount must be greater than zero.");

            var frequency = RecurringIncomeSchedule.NormalizeFrequency(dto.Frequency);
            var (customInterval, customUnit) = RecurringIncomeSchedule.ValidateCustom(frequency, dto.CustomInterval, dto.CustomUnit);
            var recordingMode = NormalizeRecordingMode(dto.RecordingMode);
            var currency = NormalizeCurrency(dto.Currency);

            await ValidateDepositAccountAsync(userId, dto.DepositAccountId);
            await ValidateIncomeCategoryAsync(userId, dto.CategoryId);

            var nextExpected = RecurringIncomeSchedule.NormalizeCalendarDate(dto.NextExpectedDate);

            // Updates future schedule only; historical payouts & WalletTransactions remain untouched.
            source.Name = name;
            source.IconCode = dto.IconCode;
            source.ExpectedAmount = dto.ExpectedAmount;
            source.Currency = currency;
            source.CategoryId = dto.CategoryId;
            source.DepositAccountId = dto.DepositAccountId;
            source.Frequency = frequency;
            source.CustomInterval = customInterval;
            source.CustomUnit = customUnit;
            source.NextExpectedDate = nextExpected;
            source.AnchorDay = nextExpected.Day;
            source.RecordingMode = recordingMode;
            source.Notes = string.IsNullOrWhiteSpace(dto.Notes) ? null : dto.Notes.Trim();
            source.UpdatedAt = DateTime.UtcNow;

            await _sourceRepo.UpdateAsync(source);
            await _sourceRepo.SaveAsync();

            var reloaded = await _sourceRepo.GetAsync(
                s => s.Id == source.Id && s.UserId == userId,
                includeProperties: "Category,DepositAccount",
                isTracking: false) ?? source;
            var payouts = (await _payoutRepo.GetAllAsync(
                p => p.RecurringIncomeSourceId == source.Id && !p.IsDeleted,
                isTracking: false)).OrderByDescending(p => p.RecordedDate).ToList();

            return MapSourceDto(reloaded, payouts, payouts.FirstOrDefault());
        }

        public async Task<RecurringIncomeSourceDto> ToggleStatusAsync(string userId, int id, bool isActive)
        {
            var source = await _sourceRepo.GetAsync(
                s => s.Id == id && s.UserId == userId && !s.IsDeleted,
                isTracking: true) ?? throw new KeyNotFoundException("Recurring income source not found.");

            source.IsActive = isActive;
            source.UpdatedAt = DateTime.UtcNow;
            await _sourceRepo.UpdateAsync(source);
            await _sourceRepo.SaveAsync();

            var reloaded = await _sourceRepo.GetAsync(
                s => s.Id == source.Id && s.UserId == userId,
                includeProperties: "Category,DepositAccount",
                isTracking: false) ?? source;
            var payouts = (await _payoutRepo.GetAllAsync(
                p => p.RecurringIncomeSourceId == source.Id && !p.IsDeleted,
                isTracking: false)).OrderByDescending(p => p.RecordedDate).ToList();

            return MapSourceDto(reloaded, payouts, payouts.FirstOrDefault());
        }

        public async Task DeleteSourceAsync(string userId, int id, bool deletePastTransactions = false)
        {
            var source = await _sourceRepo.GetAsync(
                s => s.Id == id && s.UserId == userId && !s.IsDeleted,
                isTracking: true) ?? throw new KeyNotFoundException("Recurring income source not found.");

            source.IsDeleted = true;
            source.IsActive = false;
            source.UpdatedAt = DateTime.UtcNow;
            await _sourceRepo.UpdateAsync(source);

            if (deletePastTransactions)
            {
                var payouts = (await _payoutRepo.GetAllAsync(
                    p => p.RecurringIncomeSourceId == id && p.UserId == userId && !p.IsDeleted,
                    isTracking: true)).ToList();

                foreach (var p in payouts)
                {
                    p.IsDeleted = true;
                    await _payoutRepo.UpdateAsync(p);

                    var tx = await _txRepo.GetAsync(
                        t => t.Id == p.WalletTransactionId && t.UserId == userId && !t.IsDeleted,
                        isTracking: true);
                    if (tx != null)
                    {
                        var acc = await _accountRepo.GetAsync(
                            a => a.Id == tx.AccountId && a.UserId == userId && !a.IsDeleted,
                            isTracking: true);
                        if (acc != null)
                        {
                            acc.Balance -= tx.Amount;
                            await _accountRepo.UpdateAsync(acc);
                        }
                        tx.IsDeleted = true;
                        tx.UpdatedAt = DateTime.UtcNow;
                        await _txRepo.UpdateAsync(tx);
                    }
                }
            }

            await _sourceRepo.SaveAsync();
        }

        public async Task<RecurringIncomePayoutDto> RecordPaymentAsync(
            string userId,
            int id,
            RecordRecurringIncomePaymentDto dto)
        {
            if (dto.ActualAmount <= 0m)
                throw new ArgumentException("Payment amount must be greater than zero.");

            var source = await _sourceRepo.GetAsync(
                s => s.Id == id && s.UserId == userId && !s.IsDeleted,
                isTracking: true) ?? throw new KeyNotFoundException("Recurring income source not found.");

            var depositAccount = await ValidateDepositAccountAsync(userId, source.DepositAccountId, tracking: true);

            var paymentDate = dto.PaymentDate ?? DateTime.UtcNow;
            var scheduledDate = source.NextExpectedDate;

            var payout = await RecordPayoutInternalAsync(
                source: source,
                depositAccount: depositAccount,
                actualAmount: dto.ActualAmount,
                paymentDate: paymentDate,
                scheduledDate: scheduledDate,
                explicitExchangeRate: dto.ExchangeRate,
                notes: dto.Notes ?? source.Notes,
                recordingType: "manual",
                advanceNextExpected: true);

            return MapPayoutDto(payout);
        }

        public async Task<int> ProcessDueAutoPayoutsAsync(DateTime utcNow)
        {
            await AutoPayoutLock.WaitAsync();
            try
            {
                var today = RecurringIncomeSchedule.NormalizeCalendarDate(utcNow);
                var dueSources = (await _sourceRepo.GetAllAsync(
                    filter: s => !s.IsDeleted && s.IsActive && s.RecordingMode == "auto" && s.NextExpectedDate <= today,
                    includeProperties: "DepositAccount",
                    isTracking: true)).ToList();

                if (dueSources.Count == 0) return 0;

                Dictionary<string, decimal>? liveRates = null;
                if (_exchangeRateService != null)
                {
                    try { liveRates = await _exchangeRateService.FetchLiveRatesAgainstEgpAsync(); }
                    catch { liveRates = null; }
                }

                int createdCount = 0;
                foreach (var source in dueSources)
                {
                    var account = source.DepositAccount;
                    if (account == null || account.IsDeleted) continue;

                    // Process up to 12 overdue occurrences in case server was down, advancing step by step
                    for (int guard = 0; guard < 12 && source.NextExpectedDate <= today; guard++)
                    {
                        var scheduledDate = RecurringIncomeSchedule.NormalizeCalendarDate(source.NextExpectedDate);

                        var alreadyExists = await _payoutRepo.AnyAsync(p =>
                            p.RecurringIncomeSourceId == source.Id &&
                            p.ScheduledDate == scheduledDate &&
                            !p.IsDeleted);

                        if (alreadyExists)
                        {
                            source.NextExpectedDate = RecurringIncomeSchedule.AdvanceNextDate(
                                scheduledDate, source.Frequency, source.AnchorDay, source.CustomInterval, source.CustomUnit);
                            source.UpdatedAt = DateTime.UtcNow;
                            await _sourceRepo.UpdateAsync(source);
                            await _sourceRepo.SaveAsync();
                            continue;
                        }

                        if (!TryResolveAutoRates(source.Currency, account.Currency, liveRates, out var srcToAccRate, out var accToEgpRate))
                        {
                            _logger.LogWarning(
                                "Skipping auto-payout for RecurringIncomeSource {SourceId}: missing exchange rate for {SrcCur} -> {AccCur}.",
                                source.Id, source.Currency, account.Currency);
                            break;
                        }

                        var creditedAmount = SpendingAccountingRules.RoundBase(source.ExpectedAmount * srcToAccRate);
                        if (creditedAmount <= 0m) break;

                        try
                        {
                            var tx = new WalletTransaction
                            {
                                UserId = source.UserId,
                                AccountId = account.Id,
                                CategoryId = source.CategoryId,
                                Title = source.Name,
                                Description = source.Notes ?? $"Auto-added recurring income: {source.Name}",
                                Amount = creditedAmount,
                                Currency = account.Currency,
                                ExchangeRate = accToEgpRate,
                                Type = "Income",
                                Tags = $"recurring_income:{source.Id};auto_added",
                                TransactionDate = scheduledDate,
                                CreatedAt = DateTime.UtcNow
                            };
                            await _txRepo.CreateAsync(tx);
                            await _txRepo.SaveAsync();

                            account.Balance += creditedAmount;
                            await _accountRepo.UpdateAsync(account);

                            var payout = new RecurringIncomePayout
                            {
                                UserId = source.UserId,
                                RecurringIncomeSourceId = source.Id,
                                ScheduledDate = scheduledDate,
                                RecordedDate = scheduledDate,
                                SourceAmount = source.ExpectedAmount,
                                CreditedAmount = creditedAmount,
                                ExchangeRate = srcToAccRate,
                                WalletTransactionId = tx.Id,
                                RecordingType = "auto",
                                CreatedAt = DateTime.UtcNow
                            };
                            await _payoutRepo.CreateAsync(payout);

                            source.NextExpectedDate = RecurringIncomeSchedule.AdvanceNextDate(
                                scheduledDate, source.Frequency, source.AnchorDay, source.CustomInterval, source.CustomUnit);
                            source.UpdatedAt = DateTime.UtcNow;
                            await _sourceRepo.UpdateAsync(source);

                            await _payoutRepo.SaveAsync();
                            createdCount++;
                        }
                        catch (Exception ex)
                        {
                            _logger.LogWarning(ex,
                                "Concurrent or duplicate auto-payout skipped for RecurringIncomeSource {SourceId} on {Date}.",
                                source.Id, scheduledDate);
                            break;
                        }
                    }
                }

                return createdCount;
            }
            finally
            {
                AutoPayoutLock.Release();
            }
        }

        private async Task<RecurringIncomePayout> RecordPayoutInternalAsync(
            RecurringIncomeSource source,
            Account depositAccount,
            decimal actualAmount,
            DateTime paymentDate,
            DateTime scheduledDate,
            decimal? explicitExchangeRate,
            string? notes,
            string recordingType,
            bool advanceNextExpected)
        {
            var srcCur = NormalizeCurrency(source.Currency);
            var accCur = NormalizeCurrency(depositAccount.Currency);

            decimal srcToAccRate;
            if (string.Equals(srcCur, accCur, StringComparison.OrdinalIgnoreCase))
            {
                srcToAccRate = 1.0m;
            }
            else if (explicitExchangeRate.HasValue && explicitExchangeRate.Value > 0m)
            {
                srcToAccRate = explicitExchangeRate.Value;
            }
            else
            {
                var rates = _exchangeRateService != null ? await _exchangeRateService.FetchLiveRatesAgainstEgpAsync() : null;
                if (!TryResolvePairRate(srcCur, accCur, rates, out srcToAccRate))
                {
                    throw new ArgumentException($"Exchange rate from {srcCur} to {accCur} is required.");
                }
            }

            decimal accToEgpRate;
            if (string.Equals(accCur, "EGP", StringComparison.OrdinalIgnoreCase))
            {
                accToEgpRate = 1.0m;
            }
            else
            {
                var rates = _exchangeRateService != null ? await _exchangeRateService.FetchLiveRatesAgainstEgpAsync() : null;
                if (rates != null && rates.TryGetValue(accCur, out var liveAccRate) && liveAccRate > 0m)
                {
                    accToEgpRate = liveAccRate;
                }
                else if (string.Equals(srcCur, "EGP", StringComparison.OrdinalIgnoreCase) && srcToAccRate > 0m)
                {
                    accToEgpRate = Math.Round(1.0m / srcToAccRate, 6);
                }
                else
                {
                    throw new ArgumentException($"Exchange rate from {accCur} to EGP is required.");
                }
            }

            var creditedAmount = SpendingAccountingRules.RoundBase(actualAmount * srcToAccRate);
            var normalizedPaymentDate = RecurringIncomeSchedule.NormalizeCalendarDate(paymentDate);
            var normalizedScheduled = RecurringIncomeSchedule.NormalizeCalendarDate(scheduledDate);

            // If user manually records multiple payments on the same day or for an unscheduled date,
            // ensure (sourceId, scheduledDate) stays unique by falling back to next free slot if needed.
            var slotTaken = await _payoutRepo.AnyAsync(p =>
                p.RecurringIncomeSourceId == source.Id &&
                p.ScheduledDate == normalizedScheduled &&
                !p.IsDeleted);
            if (slotTaken)
            {
                normalizedScheduled = normalizedPaymentDate;
                while (await _payoutRepo.AnyAsync(p =>
                    p.RecurringIncomeSourceId == source.Id &&
                    p.ScheduledDate == normalizedScheduled &&
                    !p.IsDeleted))
                {
                    normalizedScheduled = normalizedScheduled.AddTicks(1);
                }
            }

            var tx = new WalletTransaction
            {
                UserId = source.UserId,
                AccountId = depositAccount.Id,
                CategoryId = source.CategoryId,
                Title = source.Name,
                Description = string.IsNullOrWhiteSpace(notes) ? source.Notes : notes.Trim(),
                Amount = creditedAmount,
                Currency = accCur,
                ExchangeRate = accToEgpRate,
                Type = "Income",
                Tags = $"recurring_income:{source.Id}",
                TransactionDate = normalizedPaymentDate,
                CreatedAt = DateTime.UtcNow
            };
            await _txRepo.CreateAsync(tx);
            await _txRepo.SaveAsync();

            depositAccount.Balance += creditedAmount;
            await _accountRepo.UpdateAsync(depositAccount);

            var payout = new RecurringIncomePayout
            {
                UserId = source.UserId,
                RecurringIncomeSourceId = source.Id,
                ScheduledDate = normalizedScheduled,
                RecordedDate = normalizedPaymentDate,
                SourceAmount = actualAmount,
                CreditedAmount = creditedAmount,
                ExchangeRate = srcToAccRate,
                WalletTransactionId = tx.Id,
                RecordingType = recordingType,
                CreatedAt = DateTime.UtcNow
            };
            await _payoutRepo.CreateAsync(payout);

            if (advanceNextExpected)
            {
                source.NextExpectedDate = RecurringIncomeSchedule.AdvanceNextDate(
                    source.NextExpectedDate,
                    source.Frequency,
                    source.AnchorDay,
                    source.CustomInterval,
                    source.CustomUnit);
                source.UpdatedAt = DateTime.UtcNow;
                await _sourceRepo.UpdateAsync(source);
            }

            await _payoutRepo.SaveAsync();
            return payout;
        }

        private static bool TryResolveAutoRates(
            string sourceCurrency,
            string accountCurrency,
            Dictionary<string, decimal>? liveRates,
            out decimal srcToAccRate,
            out decimal accToEgpRate)
        {
            srcToAccRate = 1.0m;
            accToEgpRate = 1.0m;

            var srcCur = NormalizeCurrency(sourceCurrency);
            var accCur = NormalizeCurrency(accountCurrency);

            if (!string.Equals(srcCur, accCur, StringComparison.OrdinalIgnoreCase))
            {
                if (!TryResolvePairRate(srcCur, accCur, liveRates, out srcToAccRate))
                    return false;
            }

            if (!string.Equals(accCur, "EGP", StringComparison.OrdinalIgnoreCase))
            {
                if (liveRates != null && liveRates.TryGetValue(accCur, out var r) && r > 0m)
                    accToEgpRate = r;
                else
                    return false;
            }

            return true;
        }

        private static bool TryResolvePairRate(
            string fromCur,
            string toCur,
            Dictionary<string, decimal>? ratesAgainstEgp,
            out decimal rate)
        {
            rate = 0m;
            if (string.Equals(fromCur, toCur, StringComparison.OrdinalIgnoreCase))
            {
                rate = 1.0m;
                return true;
            }
            if (ratesAgainstEgp == null) return false;

            decimal fromToEgp = 0m;
            decimal toToEgp = 0m;
            if (string.Equals(fromCur, "EGP", StringComparison.OrdinalIgnoreCase)) fromToEgp = 1.0m;
            else if (ratesAgainstEgp.TryGetValue(fromCur, out var r1)) fromToEgp = r1;

            if (string.Equals(toCur, "EGP", StringComparison.OrdinalIgnoreCase)) toToEgp = 1.0m;
            else if (ratesAgainstEgp.TryGetValue(toCur, out var r2)) toToEgp = r2;

            if (fromToEgp <= 0m || toToEgp <= 0m) return false;
            rate = Math.Round(fromToEgp / toToEgp, 6);
            return rate > 0m;
        }

        private async Task<Account> ValidateDepositAccountAsync(string userId, int accountId, bool tracking = true)
        {
            var acc = await _accountRepo.GetAsync(
                a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: tracking);
            if (acc == null)
                throw new ArgumentException("Deposit account not found.");

            var typeLower = (acc.Type ?? string.Empty).Trim().ToLowerInvariant();
            if (typeLower is "certificate" or "credit_card" or "investment" or "gold" or "silver" or "real_estate" or "car" or "business" or "other_asset" or "savings_goal")
                throw new ArgumentException("Deposit account must be a spendable cash, bank, or wallet account.");

            return acc;
        }

        private async Task ValidateIncomeCategoryAsync(string userId, int? categoryId)
        {
            if (!categoryId.HasValue) return;
            var cat = await _categoryRepo.GetAsync(
                c => c.Id == categoryId.Value && (c.UserId == null || c.UserId == userId),
                isTracking: false);
            if (cat == null)
                throw new ArgumentException("Category not found.");
        }

        private static string NormalizeRecordingMode(string? mode)
        {
            var m = (mode ?? "manual").Trim().ToLowerInvariant();
            return m switch
            {
                "manual" or "auto" => m,
                _ => throw new ArgumentException("Recording mode must be 'manual' or 'auto'.")
            };
        }

        private static string NormalizeCurrency(string? currency) =>
            string.IsNullOrWhiteSpace(currency) ? "EGP" : currency.Trim().ToUpperInvariant();

        private static RecurringIncomeSourceDto MapSourceDto(
            RecurringIncomeSource s,
            List<RecurringIncomePayout> payouts,
            RecurringIncomePayout? last) => new()
        {
            Id = s.Id,
            Name = s.Name,
            IconCode = s.IconCode,
            ExpectedAmount = s.ExpectedAmount,
            Currency = s.Currency,
            CategoryId = s.CategoryId,
            CategoryNameAr = s.Category?.NameAr,
            CategoryNameEn = s.Category?.NameEn,
            DepositAccountId = s.DepositAccountId,
            DepositAccountName = s.DepositAccount?.Name,
            DepositAccountCurrency = s.DepositAccount?.Currency,
            Frequency = s.Frequency,
            CustomInterval = s.CustomInterval,
            CustomUnit = s.CustomUnit,
            NextExpectedDate = s.NextExpectedDate,
            RecordingMode = s.RecordingMode,
            Notes = s.Notes,
            IsActive = s.IsActive,
            LastPayoutDate = last?.RecordedDate,
            LastPayoutAmount = last?.SourceAmount,
            LastPayoutType = last?.RecordingType,
            RecentPayouts = payouts.Take(5).Select(MapPayoutDto).ToList()
        };

        private static RecurringIncomePayoutDto MapPayoutDto(RecurringIncomePayout p) => new()
        {
            Id = p.Id,
            RecurringIncomeSourceId = p.RecurringIncomeSourceId,
            ScheduledDate = p.ScheduledDate,
            RecordedDate = p.RecordedDate,
            SourceAmount = p.SourceAmount,
            CreditedAmount = p.CreditedAmount,
            ExchangeRate = p.ExchangeRate,
            WalletTransactionId = p.WalletTransactionId,
            RecordingType = p.RecordingType
        };
    }
}
