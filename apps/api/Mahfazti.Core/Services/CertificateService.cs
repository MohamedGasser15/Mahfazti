using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Certificates;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class CertificateService : ICertificateService
    {
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<WalletTransaction> _txRepo;
        private readonly IRepository<CertificatePayout> _payoutRepo;
        private readonly IRepository<FinancialInstitution> _instRepo;
        private readonly ILogger<CertificateService> _logger;
        private readonly IPreciousMetalsService? _metalsService;
        private readonly IRepository<CertificateMaturityTransfer>? _maturityTransferRepo;
        private readonly IRepository<CertificateGoalLink>? _goalLinkRepo;
        private readonly IRepository<SavingsGoal>? _savingsGoalRepo;

        public CertificateService(
            IRepository<Account> accountRepo,
            IRepository<WalletTransaction> txRepo,
            IRepository<CertificatePayout> payoutRepo,
            IRepository<FinancialInstitution> instRepo,
            ILogger<CertificateService> logger,
            IPreciousMetalsService? metalsService = null,
            IRepository<CertificateMaturityTransfer>? maturityTransferRepo = null,
            IRepository<CertificateGoalLink>? goalLinkRepo = null,
            IRepository<SavingsGoal>? savingsGoalRepo = null)
        {
            _accountRepo = accountRepo;
            _txRepo = txRepo;
            _payoutRepo = payoutRepo;
            _instRepo = instRepo;
            _logger = logger;
            _metalsService = metalsService;
            _maturityTransferRepo = maturityTransferRepo;
            _goalLinkRepo = goalLinkRepo;
            _savingsGoalRepo = savingsGoalRepo;
        }

        internal static string NormalizeFrequency(string? frequency)
        {
            var normalized = (frequency ?? "monthly").Trim().ToLowerInvariant();
            return normalized switch
            {
                "weekly" => "weekly",
                "monthly" => "monthly",
                "quarterly" => "quarterly",
                "semi_annual" or "semiannual" or "semi-annual" => "semi_annual",
                "annual" or "yearly" => "annual",
                _ => throw new ArgumentException($"Unsupported payout frequency '{frequency}'. Must be weekly, monthly, quarterly, semi_annual, or annual.")
            };
        }

        internal static int PeriodsPerYear(string frequency) => NormalizeFrequency(frequency) switch
        {
            "weekly" => 52,
            "monthly" => 12,
            "quarterly" => 4,
            "semi_annual" => 2,
            "annual" => 1,
            _ => 12
        };

        internal static decimal ComputeExpectedPayoutAmount(decimal principal, decimal annualYieldRate, string frequency)
        {
            if (principal <= 0m || annualYieldRate <= 0m) return 0m;
            var periods = PeriodsPerYear(frequency);
            return Math.Round(principal * (annualYieldRate / 100m) / periods, 2, MidpointRounding.AwayFromZero);
        }

        internal static decimal ComputeMonthlyEquivalent(decimal principal, decimal annualYieldRate)
        {
            if (principal <= 0m || annualYieldRate <= 0m) return 0m;
            return Math.Round(principal * (annualYieldRate / 100m) / 12m, 2, MidpointRounding.AwayFromZero);
        }

        internal static DateTime AddPeriod(DateTime date, string frequency) => NormalizeFrequency(frequency) switch
        {
            "weekly" => date.Date.AddDays(7),
            "monthly" => date.Date.AddMonths(1),
            "quarterly" => date.Date.AddMonths(3),
            "semi_annual" => date.Date.AddMonths(6),
            "annual" => date.Date.AddYears(1),
            _ => date.Date.AddMonths(1)
        };

        /// <summary>
        /// Computes the next upcoming payout date strictly after <paramref name="referenceUtc"/>'s date
        /// when <paramref name="startDate"/> is in the past, so historical fake payouts are never auto-created.
        /// </summary>
        internal static DateTime ComputeFirstScheduledDate(DateTime startDate, string frequency, DateTime referenceUtc)
        {
            var next = AddPeriod(startDate.Date, frequency);
            var today = referenceUtc.Date;
            int guard = 0;
            while (next <= today && guard < 1200)
            {
                next = AddPeriod(next, frequency);
                guard++;
            }
            return DateTime.SpecifyKind(next, DateTimeKind.Utc);
        }

        private async Task<T> ExecuteInTransactionAsync<T>(Func<Task<T>> action)
        {
            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var result = await action();
                if (dbTx != null)
                    await _accountRepo.CommitTransactionAsync();
                return result;
            }
            catch
            {
                if (dbTx != null)
                    await _accountRepo.RollbackTransactionAsync();
                throw;
            }
            finally
            {
                if (dbTx != null)
                    await dbTx.DisposeAsync();
            }
        }

        private async Task ExecuteInTransactionAsync(Func<Task> action)
        {
            await ExecuteInTransactionAsync(async () =>
            {
                await action();
                return true;
            });
        }

        private async Task<Account> GetCertificateAccountAsync(string userId, int accountId, bool isTracking = false)
        {
            var cert = await _accountRepo.GetAsync(
                a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: isTracking);

            if (cert == null)
                throw new KeyNotFoundException("Certificate account was not found.");

            if (!string.Equals(cert.Type, "certificate", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Account is not a bank certificate or deposit.");

            return cert;
        }

        private async Task<Account> ValidateLiquidAccountAsync(string userId, int accountId, string roleLabel, bool isTracking = false)
        {
            var acc = await _accountRepo.GetAsync(
                a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: isTracking);

            if (acc == null)
                throw new KeyNotFoundException($"{roleLabel} was not found.");

            if (!CreditCardService.IsLiquidPaymentAccount(acc))
                throw new InvalidOperationException($"{roleLabel} must be an active liquid financial account (cash, bank, or e-wallet).");

            return acc;
        }

        private async Task<Account> ValidateFundingSourceAccountAsync(string userId, int accountId, bool isTracking = false)
        {
            var acc = await _accountRepo.GetAsync(
                a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: isTracking);

            if (acc == null)
                throw new KeyNotFoundException("Source funding account was not found.");

            if (CreditCardService.IsLiquidPaymentAccount(acc))
                return acc;

            if (string.Equals(acc.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                IsMaturityReached(acc, DateTime.UtcNow.Date))
                return acc;

            throw new InvalidOperationException("Source funding account must be an active liquid financial account or a matured certificate.");
        }

        private static bool IsMaturityReached(Account cert, DateTime referenceDateUtc)
        {
            return string.Equals(cert.Status, "matured", StringComparison.OrdinalIgnoreCase) ||
                (cert.CertificateMaturityDate.HasValue && cert.CertificateMaturityDate.Value.Date <= referenceDateUtc.Date);
        }

        private static bool IsNextPayoutPastMaturity(Account cert)
        {
            return cert.CertificateNextPayoutDate.HasValue &&
                cert.CertificateMaturityDate.HasValue &&
                cert.CertificateNextPayoutDate.Value.Date > cert.CertificateMaturityDate.Value.Date;
        }

        private async Task<decimal> ResolveExchangeRateAsync(string fromCurrency, string toCurrency, decimal? explicitRate)
        {
            var from = fromCurrency.Trim().ToUpperInvariant();
            var to = toCurrency.Trim().ToUpperInvariant();
            if (string.Equals(from, to, StringComparison.OrdinalIgnoreCase))
            {
                if (explicitRate.HasValue && Math.Abs(explicitRate.Value - 1.0m) > 0.0001m)
                    throw new ArgumentException($"Exchange rate must be 1.0 when both accounts use {from}.");
                return 1.0m;
            }

            if (explicitRate.HasValue && explicitRate.Value > 0m)
                return explicitRate.Value;

            if (_metalsService != null)
            {
                var fetched = await _metalsService.GetExchangeRateAsync(from, to);
                if (fetched.HasValue && fetched.Value > 0m)
                    return fetched.Value;
            }

            throw new InvalidOperationException($"Reliable exchange rate from {from} to {to} is unavailable. Please provide an explicit exchange rate.");
        }

        private static string NormalizeFundingSource(string? fundingSource)
        {
            var normalized = (fundingSource ?? "already_in_bank").Trim().ToLowerInvariant();
            if (normalized is not ("from_account" or "already_in_bank"))
                throw new ArgumentException("Funding source must be 'from_account' or 'already_in_bank'.");
            return normalized;
        }

        public async Task<CertificatePreviewDto> PreviewCertificateAsync(string userId, CreateCertificateDto dto)
        {
            if (dto.PrincipalAmount <= 0m)
                throw new ArgumentException("Principal amount must be greater than zero.");
            if (dto.AnnualYieldRate <= 0m || dto.AnnualYieldRate > 100m)
                throw new ArgumentException("Annual yield rate must be between 0 and 100 percent.");

            var frequency = NormalizeFrequency(dto.PayoutFrequency);
            var fundingSource = NormalizeFundingSource(dto.FundingSource);
            var certCurrency = string.IsNullOrWhiteSpace(dto.Currency) ? "EGP" : dto.Currency.Trim().ToUpperInvariant();

            var depositAcc = await ValidateLiquidAccountAsync(userId, dto.DepositAccountId, "Deposit account");
            var todayUtc = DateTime.UtcNow.Date;
            DateTime? maturityDate = dto.MaturityDate.HasValue
                ? DateTime.SpecifyKind(dto.MaturityDate.Value.Date, DateTimeKind.Utc)
                : null;
            if (maturityDate.HasValue && maturityDate.Value < dto.StartDate.Date)
                throw new ArgumentException("Maturity date cannot be earlier than the certificate start date.");

            DateTime firstPayoutDate;
            if (dto.FirstPayoutDate.HasValue)
            {
                var explicitFirst = DateTime.SpecifyKind(dto.FirstPayoutDate.Value.Date, DateTimeKind.Utc);
                if (explicitFirst < todayUtc)
                    throw new ArgumentException("First payout date must be today or in the future.");
                if (maturityDate.HasValue && explicitFirst > maturityDate.Value)
                    throw new ArgumentException("First payout date cannot be after the maturity date.");
                firstPayoutDate = explicitFirst;
            }
            else
            {
                firstPayoutDate = ComputeFirstScheduledDate(dto.StartDate, frequency, DateTime.UtcNow);
            }

            var expectedPerPeriod = ComputeExpectedPayoutAmount(dto.PrincipalAmount, dto.AnnualYieldRate, frequency);
            var expectedMonthly = ComputeMonthlyEquivalent(dto.PrincipalAmount, dto.AnnualYieldRate);

            Account? sourceAcc = null;
            decimal? sourceDeduction = null;
            decimal rate = 1.0m;
            if (fundingSource == "from_account")
            {
                if (!dto.SourceAccountId.HasValue || dto.SourceAccountId.Value <= 0)
                    throw new ArgumentException("Source financial account is required when funding from an account.");

                sourceAcc = await ValidateFundingSourceAccountAsync(userId, dto.SourceAccountId.Value);
                rate = await ResolveExchangeRateAsync(certCurrency, sourceAcc.Currency, dto.ExchangeRate);
                sourceDeduction = Math.Round(dto.PrincipalAmount * rate, 2, MidpointRounding.AwayFromZero);
                if (sourceDeduction <= 0m)
                    throw new InvalidOperationException("Converted source deduction must be greater than zero.");
                if (string.Equals(sourceAcc.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                    sourceAcc.Balance < sourceDeduction.Value)
                    throw new InvalidOperationException("Source matured certificate does not have enough principal balance.");
            }

            return new CertificatePreviewDto
            {
                PrincipalAmount = dto.PrincipalAmount,
                Currency = certCurrency,
                AnnualYieldRate = dto.AnnualYieldRate,
                PayoutFrequency = frequency,
                ExpectedPayoutPerPeriod = expectedPerPeriod,
                ExpectedMonthlyEquivalent = expectedMonthly,
                FirstExpectedPayoutDate = firstPayoutDate,
                MaturityDate = maturityDate,
                DepositAccountId = depositAcc.Id,
                DepositAccountName = depositAcc.Name,
                DepositAccountCurrency = depositAcc.Currency,
                FundingSource = fundingSource,
                SourceAccountId = sourceAcc?.Id,
                SourceAccountName = sourceAcc?.Name,
                SourceAccountCurrency = sourceAcc?.Currency,
                SourceDeductionAmount = sourceDeduction,
                ExecutionExchangeRate = rate,
                NetWorthImpactInCertCurrency = fundingSource == "from_account" ? 0m : dto.PrincipalAmount
            };
        }

        public async Task<CertificateDetailsDto> CreateCertificateAsync(string userId, CreateCertificateDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.Name))
                throw new ArgumentException("Certificate name is required.");

            var preview = await PreviewCertificateAsync(userId, dto);

            var certId = await ExecuteInTransactionAsync(async () =>
            {
                var cert = new Account
                {
                    UserId = userId,
                    Name = dto.Name.Trim(),
                    Type = "certificate",
                    Currency = preview.Currency,
                    Balance = preview.PrincipalAmount,
                    InitialBalance = preview.PrincipalAmount,
                    InstitutionId = string.IsNullOrWhiteSpace(dto.InstitutionId) ? null : dto.InstitutionId.Trim(),
                    AnnualYieldRate = preview.AnnualYieldRate,
                    PurchasePrice = preview.PrincipalAmount,
                    HasExplicitPurchasePrice = true,
                    PurchaseDate = DateTime.SpecifyKind(dto.StartDate.Date, DateTimeKind.Utc),
                    LastValuationDate = DateTime.UtcNow,
                    CertificatePayoutFrequency = preview.PayoutFrequency,
                    CertificateDepositAccountId = preview.DepositAccountId,
                    CertificateAutoAddIncome = dto.AutoAddIncome,
                    CertificateSubscriptionActive = !preview.MaturityDate.HasValue || preview.MaturityDate.Value > DateTime.UtcNow.Date,
                    CertificateNextPayoutDate = (!preview.MaturityDate.HasValue || preview.FirstExpectedPayoutDate.Date <= preview.MaturityDate.Value.Date)
                        ? preview.FirstExpectedPayoutDate
                        : null,
                    CertificateMaturityDate = preview.MaturityDate,
                    Status = preview.MaturityDate.HasValue && preview.MaturityDate.Value.Date <= DateTime.UtcNow.Date
                        ? "matured"
                        : "active",
                    Note = dto.Note?.Trim(),
                    CreatedAt = DateTime.UtcNow
                };

                await _accountRepo.CreateAsync(cert);
                await _accountRepo.SaveAsync();

                if (preview.FundingSource == "from_account" && preview.SourceAccountId.HasValue && preview.SourceDeductionAmount.HasValue)
                {
                    var sourceAcc = await ValidateFundingSourceAccountAsync(userId, preview.SourceAccountId.Value, isTracking: true);
                    sourceAcc.Balance -= preview.SourceDeductionAmount.Value;
                    if (string.Equals(sourceAcc.Type, "certificate", StringComparison.OrdinalIgnoreCase))
                    {
                        sourceAcc.Status = "matured";
                        sourceAcc.CertificateMaturityAcknowledged = true;
                        sourceAcc.CertificateSubscriptionActive = false;
                        sourceAcc.CertificateAutoAddIncome = false;
                        sourceAcc.CertificateNextPayoutDate = null;
                    }
                    sourceAcc.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(sourceAcc);

                    var fundingTx = new WalletTransaction
                    {
                        UserId = userId,
                        AccountId = sourceAcc.Id,
                        ToAccountId = cert.Id,
                        Title = $"Fund {cert.Name}",
                        Description = $"Certificate principal transfer ({preview.PrincipalAmount:0.##} {cert.Currency})",
                        Amount = preview.SourceDeductionAmount.Value,
                        DestinationAmount = preview.PrincipalAmount,
                        Currency = sourceAcc.Currency,
                        ExchangeRate = preview.ExecutionExchangeRate,
                        Type = "Transfer",
                        Tags = "certificate_funding;capital_transfer",
                        TransactionDate = DateTime.UtcNow,
                        CreatedAt = DateTime.UtcNow
                    };
                    await _txRepo.CreateAsync(fundingTx);
                    await _accountRepo.SaveAsync();
                }

                return cert.Id;
            });

            return await GetCertificateDetailsAsync(userId, certId);
        }

        public async Task<CertificateDetailsDto> GetCertificateDetailsAsync(string userId, int accountId)
        {
            var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: false);
            var frequency = string.IsNullOrWhiteSpace(cert.CertificatePayoutFrequency)
                ? "monthly"
                : NormalizeFrequency(cert.CertificatePayoutFrequency);
            var rate = cert.AnnualYieldRate ?? 0m;

            FinancialInstitution? inst = null;
            if (!string.IsNullOrWhiteSpace(cert.InstitutionId))
            {
                inst = await _instRepo.GetAsync(i => i.Id == cert.InstitutionId, isTracking: false);
            }

            Account? depositAcc = null;
            bool depositValid = false;
            if (cert.CertificateDepositAccountId.HasValue)
            {
                depositAcc = await _accountRepo.GetAsync(
                    a => a.Id == cert.CertificateDepositAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: false);
                depositValid = depositAcc != null && CreditCardService.IsLiquidPaymentAccount(depositAcc);
            }

            var payouts = (await _payoutRepo.GetAllAsync(
                p => p.CertificateAccountId == cert.Id && p.UserId == userId && !p.IsDeleted,
                isTracking: false)) ?? new List<CertificatePayout>();

            var depositIds = payouts.Select(p => p.DepositAccountId).Distinct().ToHashSet();
            var depositAccounts = depositIds.Count == 0
                ? new Dictionary<int, Account>()
                : ((await _accountRepo.GetAllAsync(a => depositIds.Contains(a.Id), isTracking: false)) ?? new List<Account>())
                  .ToDictionary(a => a.Id);

            var history = payouts
                .OrderByDescending(p => p.PaidDate)
                .ThenByDescending(p => p.Id)
                .Select(p =>
                {
                    depositAccounts.TryGetValue(p.DepositAccountId, out var dep);
                    return new CertificatePayoutDto
                    {
                        Id = p.Id,
                        CertificateAccountId = p.CertificateAccountId,
                        DepositAccountId = p.DepositAccountId,
                        DepositAccountName = dep?.Name ?? "Account",
                        DepositAccountCurrency = dep?.Currency ?? cert.Currency,
                        ScheduledDate = p.ScheduledDate,
                        PaidDate = p.PaidDate,
                        Amount = p.Amount,
                        DepositedAmount = p.DepositedAmount,
                        ExchangeRate = p.ExchangeRate,
                        Source = p.Source,
                        WalletTransactionId = p.WalletTransactionId,
                        Note = p.Note
                    };
                })
                .ToList();

            var todayUtc = DateTime.UtcNow.Date;
            var isMatured = IsMaturityReached(cert, todayUtc);
            var pastMaturity = IsNextPayoutPastMaturity(cert);
            var effectiveSubActive = cert.CertificateSubscriptionActive && !isMatured && !pastMaturity;
            var nextExpected = effectiveSubActive ? cert.CertificateNextPayoutDate : null;
            var isDueToday = nextExpected.HasValue && nextExpected.Value.Date <= todayUtc;
            var lifecycleStatus = isMatured
                ? "matured"
                : (effectiveSubActive ? "active" : "stopped");

            return new CertificateDetailsDto
            {
                AccountId = cert.Id,
                Name = cert.Name,
                Currency = cert.Currency,
                InstitutionId = cert.InstitutionId,
                InstitutionNameAr = inst?.NameAr,
                InstitutionNameEn = inst?.NameEn,
                PrincipalAmount = cert.Balance,
                AnnualYieldRate = rate,
                PayoutFrequency = frequency,
                ExpectedPayoutPerPeriod = ComputeExpectedPayoutAmount(cert.Balance, rate, frequency),
                ExpectedMonthlyEquivalent = ComputeMonthlyEquivalent(cert.Balance, rate),
                StartedDate = cert.PurchaseDate ?? cert.CreatedAt,
                NextExpectedDate = nextExpected,
                MaturityDate = cert.CertificateMaturityDate,
                IsMatured = isMatured,
                MaturityAcknowledged = cert.CertificateMaturityAcknowledged,
                IsDueToday = isDueToday,
                LifecycleStatus = lifecycleStatus,
                DepositAccountId = cert.CertificateDepositAccountId,
                DepositAccountName = depositValid ? depositAcc?.Name : null,
                DepositAccountCurrency = depositValid ? depositAcc?.Currency : null,
                DepositAccountValid = depositValid,
                AutoAddIncome = cert.CertificateAutoAddIncome,
                SubscriptionActive = effectiveSubActive,
                TotalEarned = Math.Round(history.Sum(h => h.Amount), 2, MidpointRounding.AwayFromZero),
                Note = cert.Note,
                PaymentHistory = history,
                LinkedGoals = await LoadLinkedGoalsAsync(userId, cert)
            };
        }

        private async Task<List<CertificateLinkedGoalDto>> LoadLinkedGoalsAsync(string userId, Account cert)
        {
            if (_goalLinkRepo == null) return new List<CertificateLinkedGoalDto>();
            var links = await _goalLinkRepo.GetAllAsync(
                l => l.UserId == userId && l.CertificateAccountId == cert.Id,
                isTracking: false);
            if (links.Count == 0) return new List<CertificateLinkedGoalDto>();

            // Prefer independent SavingsGoals when repository is available
            if (_savingsGoalRepo != null)
            {
                var allGoals = await _savingsGoalRepo.GetAllAsync(
                    g => g.UserId == userId && !g.IsDeleted,
                    isTracking: false);
                var goalsById = allGoals.ToDictionary(g => g.Id);
                var goalsByLegacyId = allGoals
                    .Where(g => g.LegacySavingsAccountId.HasValue)
                    .ToDictionary(g => g.LegacySavingsAccountId!.Value);

                var legacyIds = allGoals
                    .Where(g => g.LegacySavingsAccountId.HasValue)
                    .Select(g => g.LegacySavingsAccountId!.Value)
                    .Distinct()
                    .ToHashSet();
                var legacyAccounts = legacyIds.Count == 0
                    ? new Dictionary<int, Account>()
                    : (await _accountRepo.GetAllAsync(
                        a => a.UserId == userId && !a.IsDeleted && legacyIds.Contains(a.Id),
                        isTracking: false)).ToDictionary(a => a.Id);

                var resolvedGoals = new List<SavingsGoal>();
                foreach (var l in links)
                {
                    SavingsGoal? g = null;
                    if (l.SavingsGoalId.HasValue)
                        goalsById.TryGetValue(l.SavingsGoalId.Value, out g);
                    else if (l.GoalAccountId.HasValue)
                        goalsByLegacyId.TryGetValue(l.GoalAccountId.Value, out g);

                    if (g != null && string.Equals(g.Currency, cert.Currency, StringComparison.OrdinalIgnoreCase))
                    {
                        if (!resolvedGoals.Any(x => x.Id == g.Id))
                            resolvedGoals.Add(g);
                    }
                }

                if (resolvedGoals.Count > 0)
                {
                    var orderedIds = resolvedGoals.Select(g => g.Id).OrderBy(id => id).ToList();
                    var distribution = CertificateAllocationHelper.DistributePrincipalAcrossGoals(
                        cert.Balance,
                        cert.Currency,
                        orderedIds);

                    return orderedIds.Select(id =>
                    {
                        var g = goalsById[id];
                        decimal legacyBal = 0m;
                        if (g.LegacySavingsAccountId.HasValue && legacyAccounts.TryGetValue(g.LegacySavingsAccountId.Value, out var la))
                            legacyBal = la.Balance;
                        return new CertificateLinkedGoalDto
                        {
                            GoalAccountId = g.Id,
                            TargetKind = "savings_goal",
                            GoalName = g.Name,
                            Currency = g.Currency,
                            GoalBalance = Math.Round(g.ContributedAmount + legacyBal, 2, MidpointRounding.AwayFromZero),
                            TargetSavingsGoal = g.TargetAmount > 0m ? g.TargetAmount : (decimal?)null,
                            LinkedPrincipalContribution = distribution.GetValueOrDefault(id, 0m),
                            SharedAcrossGoalsCount = orderedIds.Count
                        };
                    }).ToList();
                }
            }

            var goalIds = links.Where(l => l.GoalAccountId.HasValue).Select(l => l.GoalAccountId!.Value).Distinct().ToHashSet();
            if (goalIds.Count == 0) return new List<CertificateLinkedGoalDto>();
            var goals = await _accountRepo.GetAllAsync(
                a => a.UserId == userId && !a.IsDeleted && goalIds.Contains(a.Id),
                isTracking: false);

            var validGoals = goals
                .Where(g => string.Equals(g.Type, "savings", StringComparison.OrdinalIgnoreCase) &&
                            string.Equals(g.Currency, cert.Currency, StringComparison.OrdinalIgnoreCase))
                .ToList();
            var legacyOrderedIds = validGoals.Select(g => g.Id).OrderBy(id => id).ToList();
            var legacyDist = CertificateAllocationHelper.DistributePrincipalAcrossGoals(
                cert.Balance,
                cert.Currency,
                legacyOrderedIds);

            return validGoals
                .Select(g => new CertificateLinkedGoalDto
                {
                    GoalAccountId = g.Id,
                    TargetKind = "legacy_account",
                    GoalName = g.Name,
                    Currency = g.Currency,
                    GoalBalance = g.Balance,
                    TargetSavingsGoal = g.TargetSavingsGoal,
                    LinkedPrincipalContribution = legacyDist.GetValueOrDefault(g.Id, 0m),
                    SharedAcrossGoalsCount = legacyOrderedIds.Count
                })
                .ToList();
        }

        public async Task<CertificateDetailsDto> UpdateCertificateAsync(string userId, int accountId, UpdateCertificateDto dto)
        {
            await ExecuteInTransactionAsync(async () =>
            {
                var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: true);

                if (!string.IsNullOrWhiteSpace(dto.Name))
                    cert.Name = dto.Name.Trim();

                if (dto.AnnualYieldRate.HasValue)
                {
                    if (dto.AnnualYieldRate.Value <= 0m || dto.AnnualYieldRate.Value > 100m)
                        throw new ArgumentException("Annual yield rate must be between 0 and 100 percent.");
                    cert.AnnualYieldRate = dto.AnnualYieldRate.Value;
                }

                bool frequencyChanged = false;
                if (!string.IsNullOrWhiteSpace(dto.PayoutFrequency))
                {
                    var normalized = NormalizeFrequency(dto.PayoutFrequency);
                    if (!string.Equals(cert.CertificatePayoutFrequency, normalized, StringComparison.OrdinalIgnoreCase))
                    {
                        cert.CertificatePayoutFrequency = normalized;
                        frequencyChanged = true;
                    }
                }

                if (dto.DepositAccountId.HasValue)
                {
                    var depAcc = await ValidateLiquidAccountAsync(userId, dto.DepositAccountId.Value, "Deposit account");
                    cert.CertificateDepositAccountId = depAcc.Id;
                }

                if (dto.AutoAddIncome.HasValue)
                    cert.CertificateAutoAddIncome = dto.AutoAddIncome.Value;

                if (dto.SubscriptionActive.HasValue)
                {
                    cert.CertificateSubscriptionActive = dto.SubscriptionActive.Value;
                    if (!dto.SubscriptionActive.Value)
                    {
                        cert.CertificateAutoAddIncome = false;
                        cert.CertificateNextPayoutDate = null;
                    }
                }

                if (dto.ClearMaturityDate)
                {
                    cert.CertificateMaturityDate = null;
                    cert.CertificateMaturityAcknowledged = false;
                    if (string.Equals(cert.Status, "matured", StringComparison.OrdinalIgnoreCase))
                        cert.Status = "active";
                }
                else if (dto.MaturityDate.HasValue)
                {
                    var matDate = DateTime.SpecifyKind(dto.MaturityDate.Value.Date, DateTimeKind.Utc);
                    var startRef = (cert.PurchaseDate ?? cert.CreatedAt).Date;
                    if (matDate < startRef)
                        throw new ArgumentException("Maturity date cannot be earlier than the certificate start date.");
                    cert.CertificateMaturityDate = matDate;
                    if (matDate <= DateTime.UtcNow.Date)
                    {
                        cert.Status = "matured";
                        cert.CertificateSubscriptionActive = false;
                        cert.CertificateAutoAddIncome = false;
                        cert.CertificateNextPayoutDate = null;
                    }
                    else
                    {
                        cert.CertificateMaturityAcknowledged = false;
                        if (string.Equals(cert.Status, "matured", StringComparison.OrdinalIgnoreCase))
                            cert.Status = "active";
                        if (cert.CertificateNextPayoutDate.HasValue && cert.CertificateNextPayoutDate.Value.Date > matDate)
                        {
                            cert.CertificateNextPayoutDate = null;
                            cert.CertificateSubscriptionActive = false;
                            cert.CertificateAutoAddIncome = false;
                        }
                    }
                }

                if (dto.FirstPayoutDate.HasValue)
                {
                    var nextDate = DateTime.SpecifyKind(dto.FirstPayoutDate.Value.Date, DateTimeKind.Utc);
                    if (cert.CertificateMaturityDate.HasValue && nextDate > cert.CertificateMaturityDate.Value.Date)
                        throw new ArgumentException("Next payout date cannot be after the maturity date.");
                    cert.CertificateNextPayoutDate = nextDate;
                }

                if (dto.Note != null)
                    cert.Note = string.IsNullOrWhiteSpace(dto.Note) ? null : dto.Note.Trim();

                if (cert.CertificateSubscriptionActive && (frequencyChanged || !cert.CertificateNextPayoutDate.HasValue) && !dto.FirstPayoutDate.HasValue)
                {
                    var freq = string.IsNullOrWhiteSpace(cert.CertificatePayoutFrequency) ? "monthly" : cert.CertificatePayoutFrequency;
                    var computed = ComputeFirstScheduledDate(cert.PurchaseDate ?? cert.CreatedAt, freq, DateTime.UtcNow);
                    cert.CertificateNextPayoutDate = (cert.CertificateMaturityDate.HasValue && computed.Date > cert.CertificateMaturityDate.Value.Date)
                        ? null
                        : computed;
                }

                cert.UpdatedAt = DateTime.UtcNow;
                await _accountRepo.UpdateAsync(cert);
                await _accountRepo.SaveAsync();
            });

            return await GetCertificateDetailsAsync(userId, accountId);
        }

        public async Task<CertificatePayoutDto> RecordIncomeAsync(string userId, int accountId, RecordCertificateIncomeDto dto)
        {
            if (dto.Amount <= 0m)
                throw new ArgumentException("Income amount must be greater than zero.");

            return await ExecuteInTransactionAsync(async () =>
            {
                var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: true);
                var depId = dto.DepositAccountId ?? cert.CertificateDepositAccountId;
                if (!depId.HasValue || depId.Value <= 0)
                    throw new ArgumentException("A liquid deposit account is required to record certificate income.");

                var depositAcc = await ValidateLiquidAccountAsync(userId, depId.Value, "Deposit account", isTracking: true);
                var paidDate = dto.PaidDate ?? DateTime.UtcNow;
                var scheduledDate = DateTime.SpecifyKind(
                    (dto.ScheduledDate ?? cert.CertificateNextPayoutDate ?? paidDate).Date,
                    DateTimeKind.Utc);

                if (cert.CertificateMaturityDate.HasValue && scheduledDate > cert.CertificateMaturityDate.Value.Date)
                    throw new InvalidOperationException("Cannot record certificate income after the maturity date.");

                var duplicate = await _payoutRepo.GetAsync(
                    p => p.CertificateAccountId == cert.Id && p.ScheduledDate == scheduledDate && !p.IsDeleted,
                    isTracking: false);
                if (duplicate != null)
                    throw new InvalidOperationException("Income for this certificate and scheduled date has already been recorded.");

                var rate = await ResolveExchangeRateAsync(cert.Currency, depositAcc.Currency, dto.ExchangeRate);
                var depositedAmount = Math.Round(dto.Amount * rate, 2, MidpointRounding.AwayFromZero);
                if (depositedAmount <= 0m)
                    throw new InvalidOperationException("Converted deposit amount must be greater than zero.");

                depositAcc.Balance += depositedAmount;
                depositAcc.UpdatedAt = DateTime.UtcNow;
                await _accountRepo.UpdateAsync(depositAcc);

                var tx = new WalletTransaction
                {
                    UserId = userId,
                    AccountId = depositAcc.Id,
                    Title = $"{cert.Name} Yield",
                    Description = string.IsNullOrWhiteSpace(dto.Note) ? "Certificate periodic income" : dto.Note.Trim(),
                    Amount = depositedAmount,
                    Currency = depositAcc.Currency,
                    ExchangeRate = rate,
                    Type = "Income",
                    Tags = "certificate_yield;manual",
                    TransactionDate = paidDate,
                    CreatedAt = DateTime.UtcNow
                };
                await _txRepo.CreateAsync(tx);
                await _txRepo.SaveAsync();

                var payout = new CertificatePayout
                {
                    UserId = userId,
                    CertificateAccountId = cert.Id,
                    DepositAccountId = depositAcc.Id,
                    ScheduledDate = scheduledDate,
                    PaidDate = paidDate,
                    Amount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero),
                    DepositedAmount = depositedAmount,
                    ExchangeRate = rate,
                    Source = "manual",
                    WalletTransactionId = tx.Id,
                    Note = dto.Note?.Trim(),
                    CreatedAt = DateTime.UtcNow
                };
                await _payoutRepo.CreateAsync(payout);

                if (cert.CertificateSubscriptionActive &&
                    (!cert.CertificateNextPayoutDate.HasValue || scheduledDate >= cert.CertificateNextPayoutDate.Value.Date))
                {
                    var freq = string.IsNullOrWhiteSpace(cert.CertificatePayoutFrequency) ? "monthly" : cert.CertificatePayoutFrequency;
                    var nextDate = DateTime.SpecifyKind(AddPeriod(scheduledDate, freq), DateTimeKind.Utc);
                    if (cert.CertificateMaturityDate.HasValue && nextDate.Date > cert.CertificateMaturityDate.Value.Date)
                    {
                        cert.CertificateNextPayoutDate = null;
                        cert.CertificateSubscriptionActive = false;
                        cert.CertificateAutoAddIncome = false;
                        if (cert.CertificateMaturityDate.Value.Date <= DateTime.UtcNow.Date)
                            cert.Status = "matured";
                    }
                    else
                    {
                        cert.CertificateNextPayoutDate = nextDate;
                    }
                    cert.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(cert);
                }

                await _payoutRepo.SaveAsync();

                return new CertificatePayoutDto
                {
                    Id = payout.Id,
                    CertificateAccountId = payout.CertificateAccountId,
                    DepositAccountId = payout.DepositAccountId,
                    DepositAccountName = depositAcc.Name,
                    DepositAccountCurrency = depositAcc.Currency,
                    ScheduledDate = payout.ScheduledDate,
                    PaidDate = payout.PaidDate,
                    Amount = payout.Amount,
                    DepositedAmount = payout.DepositedAmount,
                    ExchangeRate = payout.ExchangeRate,
                    Source = payout.Source,
                    WalletTransactionId = payout.WalletTransactionId,
                    Note = payout.Note
                };
            });
        }

        public async Task<CertificatePayoutDto> UpdateIncomeAsync(string userId, int accountId, int payoutId, UpdateCertificateIncomeDto dto)
        {
            if (dto.Amount <= 0m)
                throw new ArgumentException("Income amount must be greater than zero.");

            return await ExecuteInTransactionAsync(async () =>
            {
                var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: false);
                var payout = await _payoutRepo.GetAsync(
                    p => p.Id == payoutId && p.CertificateAccountId == cert.Id && p.UserId == userId && !p.IsDeleted,
                    isTracking: true);

                if (payout == null)
                    throw new KeyNotFoundException("Certificate payout record was not found.");

                var oldDepositAcc = await _accountRepo.GetAsync(
                    a => a.Id == payout.DepositAccountId && a.UserId == userId && !a.IsDeleted,
                    isTracking: true);
                if (oldDepositAcc != null)
                {
                    oldDepositAcc.Balance -= payout.DepositedAmount;
                    oldDepositAcc.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(oldDepositAcc);
                }

                var newDepositAcc = await ValidateLiquidAccountAsync(userId, dto.DepositAccountId, "Deposit account", isTracking: true);
                var rate = await ResolveExchangeRateAsync(cert.Currency, newDepositAcc.Currency, dto.ExchangeRate);
                var newDepositedAmount = Math.Round(dto.Amount * rate, 2, MidpointRounding.AwayFromZero);
                if (newDepositedAmount <= 0m)
                    throw new InvalidOperationException("Converted deposit amount must be greater than zero.");

                newDepositAcc.Balance += newDepositedAmount;
                newDepositAcc.UpdatedAt = DateTime.UtcNow;
                await _accountRepo.UpdateAsync(newDepositAcc);

                var paidDate = dto.PaidDate ?? payout.PaidDate;
                if (payout.WalletTransactionId.HasValue)
                {
                    var tx = await _txRepo.GetAsync(
                        t => t.Id == payout.WalletTransactionId.Value && t.UserId == userId && !t.IsDeleted,
                        isTracking: true);
                    if (tx != null)
                    {
                        tx.AccountId = newDepositAcc.Id;
                        tx.Amount = newDepositedAmount;
                        tx.Currency = newDepositAcc.Currency;
                        tx.ExchangeRate = rate;
                        tx.TransactionDate = paidDate;
                        tx.Description = string.IsNullOrWhiteSpace(dto.Note) ? tx.Description : dto.Note.Trim();
                        tx.UpdatedAt = DateTime.UtcNow;
                        await _txRepo.UpdateAsync(tx);
                    }
                }

                payout.DepositAccountId = newDepositAcc.Id;
                payout.Amount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
                payout.DepositedAmount = newDepositedAmount;
                payout.ExchangeRate = rate;
                payout.PaidDate = paidDate;
                payout.Note = dto.Note?.Trim();
                payout.UpdatedAt = DateTime.UtcNow;
                await _payoutRepo.UpdateAsync(payout);
                await _payoutRepo.SaveAsync();

                return new CertificatePayoutDto
                {
                    Id = payout.Id,
                    CertificateAccountId = payout.CertificateAccountId,
                    DepositAccountId = payout.DepositAccountId,
                    DepositAccountName = newDepositAcc.Name,
                    DepositAccountCurrency = newDepositAcc.Currency,
                    ScheduledDate = payout.ScheduledDate,
                    PaidDate = payout.PaidDate,
                    Amount = payout.Amount,
                    DepositedAmount = payout.DepositedAmount,
                    ExchangeRate = payout.ExchangeRate,
                    Source = payout.Source,
                    WalletTransactionId = payout.WalletTransactionId,
                    Note = payout.Note
                };
            });
        }

        public async Task<bool> DeleteIncomeAsync(string userId, int accountId, int payoutId)
        {
            return await ExecuteInTransactionAsync(async () =>
            {
                var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: false);
                var payout = await _payoutRepo.GetAsync(
                    p => p.Id == payoutId && p.CertificateAccountId == cert.Id && p.UserId == userId && !p.IsDeleted,
                    isTracking: true);

                if (payout == null)
                    return false;

                var depositAcc = await _accountRepo.GetAsync(
                    a => a.Id == payout.DepositAccountId && a.UserId == userId && !a.IsDeleted,
                    isTracking: true);
                if (depositAcc != null)
                {
                    depositAcc.Balance -= payout.DepositedAmount;
                    depositAcc.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(depositAcc);
                }

                if (payout.WalletTransactionId.HasValue)
                {
                    var tx = await _txRepo.GetAsync(
                        t => t.Id == payout.WalletTransactionId.Value && t.UserId == userId && !t.IsDeleted,
                        isTracking: true);
                    if (tx != null)
                    {
                        tx.IsDeleted = true;
                        tx.UpdatedAt = DateTime.UtcNow;
                        await _txRepo.UpdateAsync(tx);
                    }
                }

                payout.IsDeleted = true;
                payout.UpdatedAt = DateTime.UtcNow;
                await _payoutRepo.UpdateAsync(payout);
                await _payoutRepo.SaveAsync();
                return true;
            });
        }

        public async Task<CertificateDetailsDto> DeleteSubscriptionAsync(string userId, int accountId)
        {
            var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: true);
            cert.CertificateSubscriptionActive = false;
            cert.CertificateAutoAddIncome = false;
            cert.CertificateNextPayoutDate = null;
            cert.UpdatedAt = DateTime.UtcNow;
            await _accountRepo.UpdateAsync(cert);
            await _accountRepo.SaveAsync();
            return await GetCertificateDetailsAsync(userId, accountId);
        }

        public async Task<CertificateDetailsDto> AcknowledgeMaturityAsync(string userId, int accountId)
        {
            var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: true);
            cert.Status = "matured";
            cert.CertificateMaturityAcknowledged = true;
            cert.CertificateSubscriptionActive = false;
            cert.CertificateAutoAddIncome = false;
            cert.CertificateNextPayoutDate = null;
            cert.UpdatedAt = DateTime.UtcNow;
            await _accountRepo.UpdateAsync(cert);
            await _accountRepo.SaveAsync();
            return await GetCertificateDetailsAsync(userId, accountId);
        }

        public async Task<CertificateDetailsDto> TransferMaturedPrincipalToGoalAsync(string userId, int accountId, TransferMaturedPrincipalDto dto)
        {
            var amount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
            if (amount <= 0m)
                throw new ArgumentException("Transfer amount must be greater than zero.");

            if (dto.ToAccountId <= 0)
                throw new ArgumentException("Destination account is required.");

            if (string.IsNullOrWhiteSpace(dto.IdempotencyKey))
                throw new ArgumentException("IdempotencyKey is required for matured certificate principal transfer.");

            var idempotencyKey = dto.IdempotencyKey.Trim();
            var normalizedNote = string.IsNullOrWhiteSpace(dto.Note) ? null : dto.Note.Trim();

            if (_maturityTransferRepo != null)
            {
                var existing = await _maturityTransferRepo.GetAsync(
                    t => t.UserId == userId && t.CertificateAccountId == accountId && t.IdempotencyKey == idempotencyKey,
                    isTracking: false);
                if (existing != null)
                {
                    var samePayload = existing.ToAccountId == dto.ToAccountId &&
                        existing.Amount == amount &&
                        string.Equals(existing.Note ?? string.Empty, normalizedNote ?? string.Empty, StringComparison.Ordinal);
                    if (!samePayload)
                        throw new InvalidOperationException("Idempotency key was already used with different transfer parameters.");

                    return await GetCertificateDetailsAsync(userId, accountId);
                }
            }

            await ExecuteInTransactionAsync(async () =>
            {
                if (_maturityTransferRepo != null)
                {
                    var existingInTx = await _maturityTransferRepo.GetAsync(
                        t => t.UserId == userId && t.CertificateAccountId == accountId && t.IdempotencyKey == idempotencyKey,
                        isTracking: false);
                    if (existingInTx != null)
                    {
                        var samePayload = existingInTx.ToAccountId == dto.ToAccountId &&
                            existingInTx.Amount == amount &&
                            string.Equals(existingInTx.Note ?? string.Empty, normalizedNote ?? string.Empty, StringComparison.Ordinal);
                        if (!samePayload)
                            throw new InvalidOperationException("Idempotency key was already used with different transfer parameters.");
                        return;
                    }
                }

                var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: false);

                if (!IsMaturityReached(cert, DateTime.UtcNow.Date))
                    throw new InvalidOperationException("Certificate has not matured yet.");

                if (cert.CertificateMaturityAcknowledged)
                    throw new InvalidOperationException("Maturity decision has already been completed for this certificate.");

                if (dto.ExpectedAvailablePrincipal.HasValue &&
                    Math.Abs(cert.Balance - dto.ExpectedAvailablePrincipal.Value) > 0.01m)
                    throw new InvalidOperationException("Certificate principal balance has changed. Please refresh and try again.");

                if (amount > cert.Balance || cert.Balance - amount < 0m)
                    throw new InvalidOperationException("Transfer amount exceeds available certificate principal.");

                if (dto.ToAccountId == cert.Id)
                    throw new ArgumentException("Destination account must be different from the certificate account.");

                var toAccount = await _accountRepo.GetAsync(
                    a => a.Id == dto.ToAccountId && a.UserId == userId && !a.IsDeleted,
                    isTracking: true);

                if (toAccount == null)
                    throw new KeyNotFoundException("Destination goal or account was not found.");

                var isSavingsGoal = string.Equals(toAccount.Type, "savings", StringComparison.OrdinalIgnoreCase);
                if (!isSavingsGoal && !CreditCardService.IsLiquidPaymentAccount(toAccount))
                    throw new InvalidOperationException("Destination must be an active savings goal or liquid financial account.");

                if (!string.Equals(cert.Currency, toAccount.Currency, StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException($"Currency mismatch: certificate is in {cert.Currency} while destination account is in {toAccount.Currency}.");

                var now = DateTime.UtcNow;
                if (_accountRepo is ICertificateAtomicRepository atomicRepo)
                {
                    var debitedRows = await atomicRepo.TryAtomicDebitMaturedCertificateAsync(
                        cert.Id,
                        userId,
                        amount,
                        now);
                    if (debitedRows != 1)
                    {
                        if (_maturityTransferRepo != null)
                        {
                            var raced = await _maturityTransferRepo.GetAsync(
                                t => t.UserId == userId && t.CertificateAccountId == accountId && t.IdempotencyKey == idempotencyKey,
                                isTracking: false);
                            if (raced != null)
                            {
                                var samePayload = raced.ToAccountId == dto.ToAccountId &&
                                    raced.Amount == amount &&
                                    string.Equals(raced.Note ?? string.Empty, normalizedNote ?? string.Empty, StringComparison.Ordinal);
                                if (!samePayload)
                                    throw new InvalidOperationException("Idempotency key was already used with different transfer parameters.");
                                return;
                            }
                        }
                        throw new InvalidOperationException("Maturity decision has already been completed or principal balance has changed.");
                    }
                }
                else
                {
                    var trackedCert = await GetCertificateAccountAsync(userId, accountId, isTracking: true);
                    trackedCert.Balance = Math.Round(trackedCert.Balance - amount, 2, MidpointRounding.AwayFromZero);
                    trackedCert.Status = "matured";
                    trackedCert.CertificateMaturityAcknowledged = true;
                    trackedCert.CertificateSubscriptionActive = false;
                    trackedCert.CertificateAutoAddIncome = false;
                    trackedCert.CertificateNextPayoutDate = null;
                    trackedCert.UpdatedAt = now;
                    await _accountRepo.UpdateAsync(trackedCert);
                    await _accountRepo.SaveAsync();
                }

                toAccount.Balance = Math.Round(toAccount.Balance + amount, 2, MidpointRounding.AwayFromZero);
                toAccount.UpdatedAt = now;

                await _accountRepo.UpdateAsync(toAccount);
                await _accountRepo.SaveAsync();

                var tx = new WalletTransaction
                {
                    UserId = userId,
                    AccountId = cert.Id,
                    ToAccountId = toAccount.Id,
                    Title = $"تحويل أصل {cert.Name} إلى {toAccount.Name}",
                    Description = normalizedNote ?? "Matured certificate principal transfer",
                    Amount = amount,
                    TransferFee = 0m,
                    Currency = cert.Currency,
                    Type = "Transfer",
                    Tags = "certificate_maturity_transfer",
                    TransactionDate = now,
                    CreatedAt = now
                };
                await _txRepo.CreateAsync(tx);
                await _txRepo.SaveAsync();

                if (_maturityTransferRepo != null)
                {
                    await _maturityTransferRepo.CreateAsync(new CertificateMaturityTransfer
                    {
                        UserId = userId,
                        CertificateAccountId = cert.Id,
                        IdempotencyKey = idempotencyKey,
                        ToAccountId = toAccount.Id,
                        Amount = amount,
                        Note = normalizedNote,
                        WalletTransactionId = tx.Id,
                        CreatedAt = now
                    });
                    await _maturityTransferRepo.SaveAsync();
                }
            });

            return await GetCertificateDetailsAsync(userId, accountId);
        }

        public async Task<CertificateDetailsDto> LinkCertificateToGoalAsync(string userId, int accountId, int goalAccountId, string? targetKind = null)
        {
            if (_goalLinkRepo == null)
                throw new InvalidOperationException("Goal linking repository is unavailable.");
            if (goalAccountId <= 0)
                throw new ArgumentException("Savings goal is required.");

            var cert = await GetCertificateAccountAsync(userId, accountId, isTracking: false);
            var normalizedKind = targetKind?.Trim().ToLowerInvariant();
            bool checkIndependent = normalizedKind != "legacy_account";
            bool checkLegacy = normalizedKind != "savings_goal";

            // 1. Check independent SavingsGoal when allowed
            SavingsGoal? independentGoal = (checkIndependent && _savingsGoalRepo != null)
                ? await _savingsGoalRepo.GetAsync(
                    g => g.Id == goalAccountId && g.UserId == userId && !g.IsDeleted,
                    isTracking: false)
                : null;

            if (independentGoal != null)
            {
                if (!string.Equals(cert.Currency, independentGoal.Currency, StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException($"Currency mismatch: certificate is in {cert.Currency} while savings goal is in {independentGoal.Currency}.");

                var existingInd = await _goalLinkRepo.GetAsync(
                    l => l.UserId == userId && l.CertificateAccountId == cert.Id &&
                         (l.SavingsGoalId == independentGoal.Id ||
                          (independentGoal.LegacySavingsAccountId != null && l.GoalAccountId == independentGoal.LegacySavingsAccountId)),
                    isTracking: false);

                if (existingInd == null)
                {
                    await _goalLinkRepo.CreateAsync(new CertificateGoalLink
                    {
                        UserId = userId,
                        CertificateAccountId = cert.Id,
                        SavingsGoalId = independentGoal.Id,
                        GoalAccountId = independentGoal.LegacySavingsAccountId,
                        CreatedAt = DateTime.UtcNow
                    });
                    await _goalLinkRepo.SaveAsync();
                }

                return await GetCertificateDetailsAsync(userId, accountId);
            }

            if (!checkLegacy)
                throw new KeyNotFoundException("Savings goal was not found.");

            // 2. Fallback or explicit legacy savings Account ID
            var goal = await _accountRepo.GetAsync(
                a => a.Id == goalAccountId && a.UserId == userId && !a.IsDeleted,
                isTracking: false);

            if (goal == null)
                throw new KeyNotFoundException("Savings goal was not found.");

            if (!string.Equals(goal.Type, "savings", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Only a savings goal can be linked to a certificate.");

            if (!string.Equals(cert.Currency, goal.Currency, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException($"Currency mismatch: certificate is in {cert.Currency} while savings goal is in {goal.Currency}.");

            int? mappedSavingsGoalId = null;
            if (_savingsGoalRepo != null)
            {
                var synced = await _savingsGoalRepo.GetAsync(
                    g => g.UserId == userId && !g.IsDeleted && g.LegacySavingsAccountId == goal.Id,
                    isTracking: false);
                mappedSavingsGoalId = synced?.Id;
            }

            var existing = await _goalLinkRepo.GetAsync(
                l => l.UserId == userId && l.CertificateAccountId == cert.Id &&
                     (l.GoalAccountId == goal.Id || (mappedSavingsGoalId != null && l.SavingsGoalId == mappedSavingsGoalId)),
                isTracking: false);

            if (existing == null)
            {
                await _goalLinkRepo.CreateAsync(new CertificateGoalLink
                {
                    UserId = userId,
                    CertificateAccountId = cert.Id,
                    SavingsGoalId = mappedSavingsGoalId,
                    GoalAccountId = goal.Id,
                    CreatedAt = DateTime.UtcNow
                });
                await _goalLinkRepo.SaveAsync();
            }

            return await GetCertificateDetailsAsync(userId, accountId);
        }

        public async Task<CertificateDetailsDto> UnlinkCertificateFromGoalAsync(string userId, int accountId, int goalAccountId, string? targetKind = null)
        {
            if (_goalLinkRepo == null)
                throw new InvalidOperationException("Goal linking repository is unavailable.");

            await GetCertificateAccountAsync(userId, accountId, isTracking: false);
            var normalizedKind = targetKind?.Trim().ToLowerInvariant();

            CertificateGoalLink? existing = null;
            if (normalizedKind == "legacy_account")
            {
                int? mappedGoalId = null;
                if (_savingsGoalRepo != null)
                {
                    var synced = await _savingsGoalRepo.GetAsync(
                        sg => sg.LegacySavingsAccountId == goalAccountId && sg.UserId == userId && !sg.IsDeleted,
                        isTracking: false);
                    mappedGoalId = synced?.Id;
                }
                existing = await _goalLinkRepo.GetAsync(
                    l => l.UserId == userId && l.CertificateAccountId == accountId &&
                         (l.GoalAccountId == goalAccountId || (mappedGoalId != null && l.SavingsGoalId == mappedGoalId)),
                    isTracking: true);
            }
            else if (normalizedKind == "savings_goal")
            {
                int? legacyAccId = null;
                if (_savingsGoalRepo != null)
                {
                    var g = await _savingsGoalRepo.GetAsync(
                        sg => sg.Id == goalAccountId && sg.UserId == userId && !sg.IsDeleted,
                        isTracking: false);
                    legacyAccId = g?.LegacySavingsAccountId;
                }
                existing = await _goalLinkRepo.GetAsync(
                    l => l.UserId == userId && l.CertificateAccountId == accountId &&
                         (l.SavingsGoalId == goalAccountId || (legacyAccId != null && l.GoalAccountId == legacyAccId)),
                    isTracking: true);
            }
            else
            {
                int? legacyAccId = null;
                if (_savingsGoalRepo != null)
                {
                    var g = await _savingsGoalRepo.GetAsync(
                        sg => sg.Id == goalAccountId && sg.UserId == userId && !sg.IsDeleted,
                        isTracking: false);
                    legacyAccId = g?.LegacySavingsAccountId;
                }
                existing = await _goalLinkRepo.GetAsync(
                    l => l.UserId == userId && l.CertificateAccountId == accountId &&
                         (l.SavingsGoalId == goalAccountId || l.GoalAccountId == goalAccountId ||
                          (legacyAccId != null && l.GoalAccountId == legacyAccId)),
                    isTracking: true);
            }

            if (existing != null)
            {
                await _goalLinkRepo.DeleteAsync(existing);
                await _goalLinkRepo.SaveAsync();
            }

            return await GetCertificateDetailsAsync(userId, accountId);
        }

        public async Task<List<CertificateUpcomingItemDto>> GetUpcomingCertificatePayoutsAsync(string userId)
        {
            var todayUtc = DateTime.UtcNow.Date;
            var certs = ((await _accountRepo.GetAllAsync(
                a => a.UserId == userId && !a.IsDeleted && a.Type == "certificate" &&
                     a.CertificateSubscriptionActive && a.CertificateNextPayoutDate != null &&
                     (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active"),
                isTracking: false)) ?? new List<Account>())
                .Where(c => !IsMaturityReached(c, todayUtc) && !IsNextPayoutPastMaturity(c))
                .ToList();

            if (certs.Count == 0)
                return new List<CertificateUpcomingItemDto>();

            var depIds = certs
                .Where(c => c.CertificateDepositAccountId.HasValue)
                .Select(c => c.CertificateDepositAccountId!.Value)
                .Distinct()
                .ToHashSet();

            var deps = depIds.Count == 0
                ? new Dictionary<int, Account>()
                : ((await _accountRepo.GetAllAsync(a => depIds.Contains(a.Id) && !a.IsDeleted, isTracking: false)) ?? new List<Account>())
                  .ToDictionary(a => a.Id);

            return certs
                .OrderBy(c => c.CertificateNextPayoutDate)
                .Select(c =>
                {
                    var freq = string.IsNullOrWhiteSpace(c.CertificatePayoutFrequency) ? "monthly" : c.CertificatePayoutFrequency;
                    var rate = c.AnnualYieldRate ?? 0m;
                    Account? dep = null;
                    if (c.CertificateDepositAccountId.HasValue)
                        deps.TryGetValue(c.CertificateDepositAccountId.Value, out dep);

                    return new CertificateUpcomingItemDto
                    {
                        CertificateAccountId = c.Id,
                        CertificateName = c.Name,
                        Currency = c.Currency,
                        PrincipalAmount = c.Balance,
                        AnnualYieldRate = rate,
                        PayoutFrequency = freq,
                        ExpectedAmount = ComputeExpectedPayoutAmount(c.Balance, rate, freq),
                        ExpectedMonthlyEquivalent = ComputeMonthlyEquivalent(c.Balance, rate),
                        NextExpectedDate = c.CertificateNextPayoutDate!.Value,
                        MaturityDate = c.CertificateMaturityDate,
                        IsDueToday = c.CertificateNextPayoutDate.Value.Date <= DateTime.UtcNow.Date,
                        DepositAccountId = c.CertificateDepositAccountId,
                        DepositAccountName = dep?.Name,
                        AutoAddIncome = c.CertificateAutoAddIncome
                    };
                })
                .ToList();
        }

        public async Task<int> ProcessDueAutoPayoutsAsync(DateTime? asOfUtc = null)
        {
            var effectiveAsOf = (asOfUtc ?? DateTime.UtcNow).Date;
            var dueCerts = (await _accountRepo.GetAllAsync(
                a => !a.IsDeleted &&
                     a.Type == "certificate" &&
                     a.CertificateSubscriptionActive &&
                     (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active") &&
                     ((a.CertificateAutoAddIncome && a.CertificateNextPayoutDate != null && a.CertificateNextPayoutDate <= effectiveAsOf) ||
                      (a.CertificateMaturityDate != null && a.CertificateMaturityDate <= effectiveAsOf) ||
                      (a.CertificateMaturityDate != null && a.CertificateNextPayoutDate != null && a.CertificateNextPayoutDate > a.CertificateMaturityDate)),
                isTracking: false)) ?? new List<Account>();

            int createdCount = 0;

            foreach (var dueCert in dueCerts)
            {
                try
                {
                    var created = await ExecuteInTransactionAsync(async () =>
                    {
                        var cert = await _accountRepo.GetAsync(
                            a => a.Id == dueCert.Id && !a.IsDeleted && a.CertificateSubscriptionActive,
                            isTracking: true);

                        if (cert == null)
                            return false;

                        if (IsMaturityReached(cert, effectiveAsOf) || IsNextPayoutPastMaturity(cert))
                        {
                            // If today == MaturityDate and NextPayoutDate == MaturityDate and AutoAddIncome is true,
                            // we still allow the final payout on MaturityDate below; otherwise close out schedule.
                            bool hasFinalPayoutOnMaturityDay =
                                cert.CertificateAutoAddIncome &&
                                cert.CertificateNextPayoutDate.HasValue &&
                                cert.CertificateMaturityDate.HasValue &&
                                cert.CertificateNextPayoutDate.Value.Date == cert.CertificateMaturityDate.Value.Date &&
                                cert.CertificateNextPayoutDate.Value.Date <= effectiveAsOf;

                            if (!hasFinalPayoutOnMaturityDay)
                            {
                                cert.CertificateNextPayoutDate = null;
                                cert.CertificateSubscriptionActive = false;
                                cert.CertificateAutoAddIncome = false;
                                if (cert.CertificateMaturityDate.HasValue && cert.CertificateMaturityDate.Value.Date <= effectiveAsOf)
                                    cert.Status = "matured";
                                cert.UpdatedAt = DateTime.UtcNow;
                                await _accountRepo.UpdateAsync(cert);
                                await _accountRepo.SaveAsync();
                                return false;
                            }
                        }

                        if (!cert.CertificateAutoAddIncome || !cert.CertificateNextPayoutDate.HasValue || cert.CertificateNextPayoutDate.Value.Date > effectiveAsOf)
                            return false;

                        if (!cert.CertificateDepositAccountId.HasValue)
                            return false;

                        var scheduledDate = DateTime.SpecifyKind(cert.CertificateNextPayoutDate.Value.Date, DateTimeKind.Utc);
                        var freq = string.IsNullOrWhiteSpace(cert.CertificatePayoutFrequency) ? "monthly" : NormalizeFrequency(cert.CertificatePayoutFrequency);
                        var existing = await _payoutRepo.GetAsync(
                            p => p.CertificateAccountId == cert.Id && p.ScheduledDate == scheduledDate && !p.IsDeleted,
                            isTracking: false);

                        if (existing != null)
                        {
                            var nextAfterExisting = DateTime.SpecifyKind(AddPeriod(scheduledDate, freq), DateTimeKind.Utc);
                            if (cert.CertificateMaturityDate.HasValue && nextAfterExisting.Date > cert.CertificateMaturityDate.Value.Date)
                            {
                                cert.CertificateNextPayoutDate = null;
                                cert.CertificateSubscriptionActive = false;
                                cert.CertificateAutoAddIncome = false;
                                if (cert.CertificateMaturityDate.Value.Date <= effectiveAsOf)
                                    cert.Status = "matured";
                            }
                            else
                            {
                                cert.CertificateNextPayoutDate = nextAfterExisting;
                            }
                            cert.UpdatedAt = DateTime.UtcNow;
                            await _accountRepo.UpdateAsync(cert);
                            await _accountRepo.SaveAsync();
                            return false;
                        }

                        var depositAcc = await _accountRepo.GetAsync(
                            a => a.Id == cert.CertificateDepositAccountId.Value && a.UserId == cert.UserId && !a.IsDeleted,
                            isTracking: true);

                        if (depositAcc == null || !CreditCardService.IsLiquidPaymentAccount(depositAcc))
                            return false;

                        var amount = ComputeExpectedPayoutAmount(cert.Balance, cert.AnnualYieldRate ?? 0m, freq);
                        if (amount <= 0m)
                            return false;

                        var fxRate = await ResolveExchangeRateAsync(cert.Currency, depositAcc.Currency, null);
                        var depositedAmount = Math.Round(amount * fxRate, 2, MidpointRounding.AwayFromZero);
                        if (depositedAmount <= 0m)
                            return false;

                        depositAcc.Balance += depositedAmount;
                        depositAcc.UpdatedAt = DateTime.UtcNow;
                        await _accountRepo.UpdateAsync(depositAcc);

                        var tx = new WalletTransaction
                        {
                            UserId = cert.UserId,
                            AccountId = depositAcc.Id,
                            Title = $"{cert.Name} Yield",
                            Description = "Auto-added certificate periodic income",
                            Amount = depositedAmount,
                            Currency = depositAcc.Currency,
                            ExchangeRate = fxRate,
                            Type = "Income",
                            Tags = "certificate_yield;auto_added",
                            TransactionDate = scheduledDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _txRepo.CreateAsync(tx);
                        await _txRepo.SaveAsync();

                        var payout = new CertificatePayout
                        {
                            UserId = cert.UserId,
                            CertificateAccountId = cert.Id,
                            DepositAccountId = depositAcc.Id,
                            ScheduledDate = scheduledDate,
                            PaidDate = scheduledDate,
                            Amount = amount,
                            DepositedAmount = depositedAmount,
                            ExchangeRate = fxRate,
                            Source = "auto",
                            WalletTransactionId = tx.Id,
                            Note = "Auto-added on schedule",
                            CreatedAt = DateTime.UtcNow
                        };
                        await _payoutRepo.CreateAsync(payout);

                        var nextDate = DateTime.SpecifyKind(AddPeriod(scheduledDate, freq), DateTimeKind.Utc);
                        if (cert.CertificateMaturityDate.HasValue && nextDate.Date > cert.CertificateMaturityDate.Value.Date)
                        {
                            cert.CertificateNextPayoutDate = null;
                            cert.CertificateSubscriptionActive = false;
                            cert.CertificateAutoAddIncome = false;
                            if (cert.CertificateMaturityDate.Value.Date <= effectiveAsOf)
                                cert.Status = "matured";
                        }
                        else
                        {
                            cert.CertificateNextPayoutDate = nextDate;
                        }
                        cert.UpdatedAt = DateTime.UtcNow;
                        await _accountRepo.UpdateAsync(cert);
                        await _payoutRepo.SaveAsync();
                        return true;
                    });

                    if (created) createdCount++;
                }
                catch (Exception ex)
                {
                    _logger.LogWarning(ex, "Skipping auto-payout for certificate {CertificateId}", dueCert.Id);
                }
            }

            return createdCount;
        }
    }
}
