using System;
using System.Collections.Generic;
using System.Linq;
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

        public CertificateService(
            IRepository<Account> accountRepo,
            IRepository<WalletTransaction> txRepo,
            IRepository<CertificatePayout> payoutRepo,
            IRepository<FinancialInstitution> instRepo,
            ILogger<CertificateService> logger,
            IPreciousMetalsService? metalsService = null)
        {
            _accountRepo = accountRepo;
            _txRepo = txRepo;
            _payoutRepo = payoutRepo;
            _instRepo = instRepo;
            _logger = logger;
            _metalsService = metalsService;
        }

        internal static string NormalizeFrequency(string? frequency)
        {
            var normalized = (frequency ?? "monthly").Trim().ToLowerInvariant();
            return normalized switch
            {
                "monthly" => "monthly",
                "quarterly" => "quarterly",
                "semi_annual" or "semiannual" or "semi-annual" => "semi_annual",
                "annual" or "yearly" => "annual",
                _ => throw new ArgumentException($"Unsupported payout frequency '{frequency}'. Must be monthly, quarterly, semi_annual, or annual.")
            };
        }

        internal static int PeriodsPerYear(string frequency) => NormalizeFrequency(frequency) switch
        {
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
            var firstPayoutDate = ComputeFirstScheduledDate(dto.StartDate, frequency, DateTime.UtcNow);
            var expectedPerPeriod = ComputeExpectedPayoutAmount(dto.PrincipalAmount, dto.AnnualYieldRate, frequency);
            var expectedMonthly = ComputeMonthlyEquivalent(dto.PrincipalAmount, dto.AnnualYieldRate);

            Account? sourceAcc = null;
            decimal? sourceDeduction = null;
            decimal rate = 1.0m;
            if (fundingSource == "from_account")
            {
                if (!dto.SourceAccountId.HasValue || dto.SourceAccountId.Value <= 0)
                    throw new ArgumentException("Source financial account is required when funding from an account.");

                sourceAcc = await ValidateLiquidAccountAsync(userId, dto.SourceAccountId.Value, "Source funding account");
                rate = await ResolveExchangeRateAsync(certCurrency, sourceAcc.Currency, dto.ExchangeRate);
                sourceDeduction = Math.Round(dto.PrincipalAmount * rate, 2, MidpointRounding.AwayFromZero);
                if (sourceDeduction <= 0m)
                    throw new InvalidOperationException("Converted source deduction must be greater than zero.");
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
                    CertificateSubscriptionActive = true,
                    CertificateNextPayoutDate = preview.FirstExpectedPayoutDate,
                    Note = dto.Note?.Trim(),
                    CreatedAt = DateTime.UtcNow
                };

                await _accountRepo.CreateAsync(cert);
                await _accountRepo.SaveAsync();

                if (preview.FundingSource == "from_account" && preview.SourceAccountId.HasValue && preview.SourceDeductionAmount.HasValue)
                {
                    var sourceAcc = await ValidateLiquidAccountAsync(userId, preview.SourceAccountId.Value, "Source funding account", isTracking: true);
                    sourceAcc.Balance -= preview.SourceDeductionAmount.Value;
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
                NextExpectedDate = cert.CertificateSubscriptionActive ? cert.CertificateNextPayoutDate : null,
                DepositAccountId = cert.CertificateDepositAccountId,
                DepositAccountName = depositValid ? depositAcc?.Name : null,
                DepositAccountCurrency = depositValid ? depositAcc?.Currency : null,
                DepositAccountValid = depositValid,
                AutoAddIncome = cert.CertificateAutoAddIncome,
                SubscriptionActive = cert.CertificateSubscriptionActive,
                TotalEarned = Math.Round(history.Sum(h => h.Amount), 2, MidpointRounding.AwayFromZero),
                Note = cert.Note,
                PaymentHistory = history
            };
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

                if (dto.Note != null)
                    cert.Note = string.IsNullOrWhiteSpace(dto.Note) ? null : dto.Note.Trim();

                if (cert.CertificateSubscriptionActive && (frequencyChanged || !cert.CertificateNextPayoutDate.HasValue))
                {
                    var freq = string.IsNullOrWhiteSpace(cert.CertificatePayoutFrequency) ? "monthly" : cert.CertificatePayoutFrequency;
                    cert.CertificateNextPayoutDate = ComputeFirstScheduledDate(cert.PurchaseDate ?? cert.CreatedAt, freq, DateTime.UtcNow);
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
                    cert.CertificateNextPayoutDate = DateTime.SpecifyKind(AddPeriod(scheduledDate, freq), DateTimeKind.Utc);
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

        public async Task<List<CertificateUpcomingItemDto>> GetUpcomingCertificatePayoutsAsync(string userId)
        {
            var certs = (await _accountRepo.GetAllAsync(
                a => a.UserId == userId && !a.IsDeleted && a.Type == "certificate" &&
                     a.CertificateSubscriptionActive && a.CertificateNextPayoutDate != null &&
                     (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active"),
                isTracking: false)) ?? new List<Account>();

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
                     a.CertificateAutoAddIncome &&
                     a.CertificateNextPayoutDate != null &&
                     a.CertificateNextPayoutDate <= effectiveAsOf &&
                     (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active"),
                isTracking: false)) ?? new List<Account>();

            int createdCount = 0;

            foreach (var dueCert in dueCerts)
            {
                try
                {
                    var created = await ExecuteInTransactionAsync(async () =>
                    {
                        var cert = await _accountRepo.GetAsync(
                            a => a.Id == dueCert.Id && !a.IsDeleted && a.CertificateSubscriptionActive && a.CertificateAutoAddIncome,
                            isTracking: true);

                        if (cert == null || !cert.CertificateNextPayoutDate.HasValue || cert.CertificateNextPayoutDate.Value.Date > effectiveAsOf)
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
                            cert.CertificateNextPayoutDate = DateTime.SpecifyKind(AddPeriod(scheduledDate, freq), DateTimeKind.Utc);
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

                        cert.CertificateNextPayoutDate = DateTime.SpecifyKind(AddPeriod(scheduledDate, freq), DateTimeKind.Utc);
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
