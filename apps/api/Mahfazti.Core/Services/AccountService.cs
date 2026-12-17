using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.Extensions.Logging;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Core.Services
{
    public class AccountService : IAccountService
    {
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<FinancialInstitution> _institutionRepo;
        private readonly IRepository<AccountMetalTransaction>? _metalTxRepo;
        private readonly IRepository<AccountMetalValuationSnapshot>? _metalSnapshotRepo;
        private readonly IRepository<AccountAssetTransaction>? _assetTxRepo;
        private readonly IRepository<WalletTransaction>? _walletTxRepo;
        private readonly IPreciousMetalsService? _metalsService;
        private readonly IMetalHistoricalDataService? _historicalMetalsService;
        private readonly IRepository<PortfolioPosition>? _portfolioPositionRepo;
        private readonly IRepository<Currency>? _currencyRepo;
        private readonly IRepository<CertificateGoalLink>? _goalLinkRepo;
        private readonly IRepository<SavingsGoal>? _savingsGoalRepo;
        private readonly IRepository<PortfolioTransaction>? _portfolioTxRepo;
        private readonly IRepository<SavingsGoalTransaction>? _savingsGoalTxRepo;
        private readonly IRepository<DailyExchangeRateHistory>? _dailyFxRepo;
        private readonly IRepository<MarketHistoryPointCache>? _marketHistoryRepo;
        private readonly IRepository<WealthSnapshot>? _wealthSnapshotRepo;
        private readonly ILogger<AccountService> _logger;

        public AccountService(
            IRepository<Account> accountRepo,
            IRepository<FinancialInstitution> institutionRepo,
            IRepository<AccountMetalTransaction> metalTxRepo,
            IRepository<AccountAssetTransaction> assetTxRepo,
            IRepository<WalletTransaction> walletTxRepo,
            IPreciousMetalsService metalsService,
            ILogger<AccountService> logger,
            IRepository<AccountMetalValuationSnapshot>? metalSnapshotRepo = null,
            IMetalHistoricalDataService? historicalMetalsService = null,
            IRepository<PortfolioPosition>? portfolioPositionRepo = null,
            IRepository<Currency>? currencyRepo = null,
            IRepository<CertificateGoalLink>? goalLinkRepo = null,
            IRepository<SavingsGoal>? savingsGoalRepo = null,
            IRepository<PortfolioTransaction>? portfolioTxRepo = null,
            IRepository<SavingsGoalTransaction>? savingsGoalTxRepo = null,
            IRepository<DailyExchangeRateHistory>? dailyFxRepo = null,
            IRepository<MarketHistoryPointCache>? marketHistoryRepo = null,
            IRepository<WealthSnapshot>? wealthSnapshotRepo = null)
        {
            _accountRepo = accountRepo;
            _institutionRepo = institutionRepo;
            _metalTxRepo = metalTxRepo;
            _metalSnapshotRepo = metalSnapshotRepo;
            _assetTxRepo = assetTxRepo;
            _walletTxRepo = walletTxRepo;
            _metalsService = metalsService;
            _historicalMetalsService = historicalMetalsService;
            _portfolioPositionRepo = portfolioPositionRepo;
            _currencyRepo = currencyRepo;
            _goalLinkRepo = goalLinkRepo;
            _savingsGoalRepo = savingsGoalRepo;
            _portfolioTxRepo = portfolioTxRepo;
            _savingsGoalTxRepo = savingsGoalTxRepo;
            _dailyFxRepo = dailyFxRepo;
            _marketHistoryRepo = marketHistoryRepo;
            _wealthSnapshotRepo = wealthSnapshotRepo;
            _logger = logger;
        }

        public AccountService(
            IRepository<Account> accountRepo,
            IRepository<FinancialInstitution> institutionRepo,
            IRepository<AccountMetalTransaction> metalTxRepo,
            IRepository<WalletTransaction> walletTxRepo,
            IPreciousMetalsService metalsService,
            ILogger<AccountService> logger)
            : this(accountRepo, institutionRepo, metalTxRepo, null!, walletTxRepo, metalsService, logger)
        {
        }

        public AccountService(
            IRepository<Account> accountRepo,
            IRepository<FinancialInstitution> institutionRepo,
            ILogger<AccountService> logger)
            : this(accountRepo, institutionRepo, null!, null!, null!, null!, logger)
        {
        }

        private static bool IsActiveAccount(Account a) =>
            !a.IsDeleted && (string.IsNullOrWhiteSpace(a.Status) || a.Status.Equals("active", StringComparison.OrdinalIgnoreCase));

        public async Task<List<AccountDto>> GetAccountsAsync(string userId, bool includeArchived = false)
        {
            try
            {
                await EnsureDefaultAccountAsync(userId);
                var accounts = await _accountRepo.GetAllAsync(
                    filter: a => a.UserId == userId && !a.IsDeleted &&
                                 (includeArchived || string.IsNullOrWhiteSpace(a.Status) || a.Status == "active" ||
                                  (a.Type == "certificate" && a.Status == "matured")),
                    includeProperties: "Institution",
                    orderBy: q => q.OrderByDescending(a => a.IsMain).ThenBy(a => a.CreatedAt),
                    isTracking: true
                );

                var linkedCertBalanceByGoal = new Dictionary<int, decimal>();
                var linkedCertsByGoal = new Dictionary<int, List<GoalLinkedCertificateDto>>();
                if (_goalLinkRepo != null && accounts.Any(a => string.Equals(a.Type, "savings", StringComparison.OrdinalIgnoreCase)))
                {
                    var links = await _goalLinkRepo.GetAllAsync(l => l.UserId == userId, isTracking: false);
                    var accountsById = accounts.ToDictionary(a => a.Id);
                    var validLinks = links
                        .Where(link =>
                            link.GoalAccountId.HasValue &&
                            accountsById.TryGetValue(link.CertificateAccountId, out var certAcc) &&
                            accountsById.TryGetValue(link.GoalAccountId.Value, out var goalAcc) &&
                            string.Equals(certAcc.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                            string.Equals(goalAcc.Type, "savings", StringComparison.OrdinalIgnoreCase) &&
                            string.Equals(certAcc.Currency, goalAcc.Currency, StringComparison.OrdinalIgnoreCase))
                        .ToList();

                    var goalIdsByCert = validLinks
                        .GroupBy(l => l.CertificateAccountId)
                        .ToDictionary(g => g.Key, g => g.Select(x => x.GoalAccountId!.Value).Distinct().OrderBy(id => id).ToList());

                    var todayUtc = DateTime.UtcNow.Date;
                    foreach (var kv in goalIdsByCert)
                    {
                        var certAcc = accountsById[kv.Key];
                        var orderedGoalIds = kv.Value;
                        var distribution = CertificateAllocationHelper.DistributePrincipalAcrossGoals(
                            certAcc.Balance,
                            certAcc.Currency,
                            orderedGoalIds);
                        var sharedCount = orderedGoalIds.Count;
                        var isMatured = string.Equals(certAcc.Status, "matured", StringComparison.OrdinalIgnoreCase) ||
                            (certAcc.CertificateMaturityDate.HasValue && certAcc.CertificateMaturityDate.Value.Date <= todayUtc);

                        foreach (var gId in orderedGoalIds)
                        {
                            var share = distribution.GetValueOrDefault(gId, 0m);
                            linkedCertBalanceByGoal[gId] =
                                linkedCertBalanceByGoal.GetValueOrDefault(gId) + share;

                            if (!linkedCertsByGoal.TryGetValue(gId, out var list))
                            {
                                list = new List<GoalLinkedCertificateDto>();
                                linkedCertsByGoal[gId] = list;
                            }
                            list.Add(new GoalLinkedCertificateDto
                            {
                                CertificateAccountId = certAcc.Id,
                                CertificateName = certAcc.Name,
                                Currency = certAcc.Currency,
                                CertificatePrincipal = certAcc.Balance,
                                EffectiveContribution = share,
                                SharedAcrossGoalsCount = sharedCount,
                                IsMatured = isMatured
                            });
                        }
                    }
                }

                var dtoList = new List<AccountDto>();
                var hasPortfolios = accounts.Any(a => string.Equals(a.Type, "portfolio", StringComparison.OrdinalIgnoreCase));
                var portfolioPositionsByAccount = new Dictionary<int, List<PortfolioPosition>>();
                if (hasPortfolios && _portfolioPositionRepo != null)
                {
                    var allPositions = await _portfolioPositionRepo.GetAllAsync(
                        p => p.UserId == userId && !p.IsDeleted && (p.Quantity > 0 || (p.IsQuantityUnknown && p.ManualMarketValue > 0)));
                    portfolioPositionsByAccount = allPositions
                        .GroupBy(p => p.PortfolioAccountId)
                        .ToDictionary(g => g.Key, g => g.ToList());
                }

                foreach (var acc in accounts)
                {
                    if (IsMetalAccount(acc.Type) && IsActiveAccount(acc))
                    {
                        await RefreshMetalAccountValuationAsync(acc);
                    }
                    var dto = MapToDto(acc);
                    if (linkedCertBalanceByGoal.TryGetValue(acc.Id, out var linkedBal))
                    {
                        dto.LinkedCertificatesBalance = Math.Round(linkedBal, 2, MidpointRounding.AwayFromZero);
                    }
                    if (linkedCertsByGoal.TryGetValue(acc.Id, out var linkedList))
                    {
                        dto.LinkedCertificates = linkedList;
                    }
                    if (string.Equals(acc.Type, "portfolio", StringComparison.OrdinalIgnoreCase))
                    {
                        var posList = portfolioPositionsByAccount.GetValueOrDefault(acc.Id) ?? new List<PortfolioPosition>();
                        await EnrichPortfolioAccountDtoAsync(dto, acc, posList);
                    }
                    dtoList.Add(dto);
                }

                await _accountRepo.SaveAsync();
                return dtoList;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error getting accounts for user {UserId}", userId);
                throw;
            }
        }

        public async Task<AccountDto> EnsureDefaultAccountAsync(string userId, string currency = "EGP", string? preferredLanguage = null)
        {
            var accounts = await _accountRepo.GetAllAsync(
                filter: a => a.UserId == userId && !a.IsDeleted &&
                             (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active"),
                orderBy: q => q.OrderBy(a => a.CreatedAt),
                isTracking: true
            ) ?? new List<Account>();

            var main = accounts.FirstOrDefault(a => a.IsMain) ?? accounts.FirstOrDefault();
            if (main == null)
            {
                return await CreateAccountAsync(userId, new CreateAccountDto
                {
                    Name = preferredLanguage?.StartsWith("en", StringComparison.OrdinalIgnoreCase) == true
                        ? "Main Account"
                        : "الحساب الرئيسي",
                    Type = "cash",
                    Currency = string.IsNullOrWhiteSpace(currency) ? "EGP" : currency,
                    IsMain = true
                });
            }

            if (string.Equals(main.Name, "كاش البيت", StringComparison.Ordinal))
            {
                main.Name = preferredLanguage?.StartsWith("en", StringComparison.OrdinalIgnoreCase) == true
                    ? "Main Account"
                    : "الحساب الرئيسي";
                await _accountRepo.UpdateAsync(main);
                await _accountRepo.SaveAsync();
            }

            foreach (var account in accounts)
            {
                var shouldBeMain = account.Id == main.Id;
                if (account.IsMain != shouldBeMain)
                {
                    account.IsMain = shouldBeMain;
                    await _accountRepo.UpdateAsync(account);
                }
            }

            return MapToDto(main);
        }

        public async Task<AccountDto?> GetAccountByIdAsync(int id, string userId)
        {
            var account = await _accountRepo.GetAsync(
                filter: a => a.Id == id && a.UserId == userId && !a.IsDeleted,
                includeProperties: "Institution",
                isTracking: true
            );

            if (account == null) return null;

            if (IsMetalAccount(account.Type))
            {
                await RefreshMetalAccountValuationAsync(account);
                await _accountRepo.SaveAsync();
            }

            var resultDto = MapToDto(account);
            if (string.Equals(account.Type, "portfolio", StringComparison.OrdinalIgnoreCase) && _portfolioPositionRepo != null)
            {
                var posList = await _portfolioPositionRepo.GetAllAsync(
                    p => p.UserId == userId && p.PortfolioAccountId == account.Id && !p.IsDeleted && (p.Quantity > 0 || (p.IsQuantityUnknown && p.ManualMarketValue > 0)));
                await EnrichPortfolioAccountDtoAsync(resultDto, account, posList);
            }
            return resultDto;
        }

        public async Task<AccountDto> CreateAccountAsync(string userId, CreateAccountDto dto)
        {
            ValidateValuationPreferences(dto);
            ValidateCreditCardInputs(dto.Type, dto.Balance, dto.CreditLimit);
            var validatedDefaultPaymentAccountId = await ValidateDefaultPaymentAccountAsync(
                userId,
                dto.Type,
                dto.DefaultPaymentAccountId);
            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var existingAccounts = await _accountRepo.GetAllAsync(
                    a => a.UserId == userId && !a.IsDeleted,
                    isTracking: true
                ) ?? new List<Account>();
                ValidateFundAnnualYieldRate(dto.PropertyCategory, dto.AnnualYieldRate);

                var shouldBeMain = dto.IsMain || !existingAccounts.Any(a => a.IsMain);
                var firstExistingMainId = existingAccounts.FirstOrDefault(a => a.IsMain)?.Id;
                var (institutionId, eWalletProvider) = NormalizeProviderFields(
                    dto.Type,
                    dto.InstitutionId,
                    dto.EWalletProvider);

                foreach (var acc in existingAccounts.Where(a => a.IsMain &&
                             (shouldBeMain || a.Id != firstExistingMainId)))
                {
                    acc.IsMain = false;
                    await _accountRepo.UpdateAsync(acc);
                }

                var entity = new Account
                {
                    UserId = userId,
                    Name = dto.Name.Trim(),
                    Type = dto.Type.ToLowerInvariant(),
                    Currency = string.IsNullOrWhiteSpace(dto.Currency) ? "EGP" : dto.Currency.ToUpperInvariant(),
                    Balance = dto.Balance,
                    InitialBalance = dto.Balance,
                    InstitutionId = institutionId,
                    AccountNumber = dto.AccountNumber,
                    IconCode = dto.IconCode,
                    IsMain = shouldBeMain,
                    ExcludeFromTotal = dto.ExcludeFromTotal,
                    NotificationMethod = dto.NotificationMethod,
                    CardNumbersJson = dto.CardNumbersJson,
                    ReceiveAtmWithdrawals = dto.ReceiveAtmWithdrawals,
                    CreditLimit = dto.CreditLimit,
                    BillingDay = dto.BillingDay,
                    DueDay = dto.DueDay,
                    MinPaymentPercentage = dto.MinPaymentPercentage,
                    DefaultPaymentAccountId = validatedDefaultPaymentAccountId,
                    EWalletProvider = eWalletProvider,
                    AutoAddInstapayFee = dto.AutoAddInstapayFee,
                    MetalKarat = dto.MetalKarat,
                    MetalWeightGrams = dto.MetalWeightGrams,
                    MetalPurchasePricePerGram = dto.MetalPurchasePricePerGram,
                    MetalPurchaseDate = dto.MetalPurchaseDate,
                    AutoUpdateMetalPrice = dto.AutoUpdateMetalPrice,
                    UseManualSellingPrice = dto.UseManualSellingPrice,
                    ManualSellingPricePerGram = dto.ManualSellingPricePerGram,
                    PropertyCategory = dto.PropertyCategory,
                    InvestmentPlatform = dto.InvestmentPlatform,
                    TotalInvestedAmount = dto.TotalInvestedAmount,
                    PurchasePrice = dto.PurchasePrice,
                    PurchaseDate = dto.PurchaseDate,
                    LastValuationDate = dto.LastValuationDate ?? (dto.Balance > 0 ? DateTime.UtcNow : null),
                    AnnualYieldRate = dto.AnnualYieldRate,
                    AutoEstimateValue = dto.AutoEstimateValue,
                    EstimateRateYearly = dto.EstimateRateYearly,
                    EstimateDirection = dto.EstimateDirection,
                    ReminderFrequency = dto.ReminderFrequency,
                    AssetReminderConfiguredAt = !string.IsNullOrEmpty(dto.ReminderFrequency) && dto.ReminderFrequency != "never"
                        ? DateTime.UtcNow
                        : null,
                    TargetSavingsGoal = dto.TargetSavingsGoal,
                    Note = dto.Note,
                    CreatedAt = DateTime.UtcNow
                };

                await _accountRepo.CreateAsync(entity);
                await _accountRepo.SaveAsync();

                // Opening cash is already reflected in Account.Balance. Persist a
                // matching ledger row so deleting it can reverse that balance.
                if (_walletTxRepo != null && CreditCardService.IsLiquidPaymentAccount(entity) && dto.Balance != 0m)
                {
                    Account? source = null;
                    if (dto.InitialFinancialAccountId.HasValue)
                    {
                        if (dto.Balance < 0m)
                            throw new InvalidOperationException("A negative opening balance cannot be funded from another account.");
                        source = await _accountRepo.GetAsync(
                            a => a.Id == dto.InitialFinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                            isTracking: true);
                        if (source == null || !CreditCardService.IsLiquidPaymentAccount(source))
                            throw new InvalidOperationException("The opening balance source must be an active cash, bank, or e-wallet account.");
                        if (!string.Equals(source.Currency, entity.Currency, StringComparison.OrdinalIgnoreCase))
                            throw new InvalidOperationException("Opening balance transfers require accounts in the same currency.");
                        if (source.Balance < dto.Balance)
                            throw new InvalidOperationException("The source account has insufficient balance for the opening transfer.");
                        source.Balance -= dto.Balance;
                        await _accountRepo.UpdateAsync(source);
                        await _accountRepo.SaveAsync();
                    }

                    await _walletTxRepo.CreateAsync(new WalletTransaction
                    {
                        UserId = userId,
                        AccountId = source?.Id ?? entity.Id,
                        ToAccountId = source == null ? null : entity.Id,
                        Amount = Math.Abs(dto.Balance),
                        DestinationAmount = source == null ? null : dto.Balance,
                        Currency = entity.Currency,
                        Type = source != null ? "Transfer" : dto.Balance > 0m ? "Deposit" : "Withdrawal",
                        Title = "Initial Balance",
                        Tags = "opening_balance,balance_adjustment",
                        TransactionDate = entity.CreatedAt,
                        CreatedAt = entity.CreatedAt
                    });
                    await _walletTxRepo.SaveAsync();
                }

                // If this is a precious metal account and user specified initial grams, record initial transaction
                if (IsMetalAccount(entity.Type) && dto.MetalWeightGrams.HasValue && dto.MetalWeightGrams.Value > 0 && _metalTxRepo != null)
                {
                    var karat = dto.MetalKarat ?? (entity.Type == "gold" ? "21" : "925");
                    var pricePerGram = dto.MetalPurchasePricePerGram ?? 0.0m;
                    var totalAmount = dto.MetalWeightGrams.Value * pricePerGram;

                    int? linkedWalletTxId = null;
                    if (dto.InitialFinancialAccountId.HasValue && _walletTxRepo != null)
                    {
                        var finAcc = await _accountRepo.GetAsync(
                            a => a.Id == dto.InitialFinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                            isTracking: true);

                        if (finAcc != null && totalAmount > 0)
                        {
                            var finCurrency = finAcc.Currency.Trim().ToUpperInvariant();
                            var entityCurrency = entity.Currency.Trim().ToUpperInvariant();
                            decimal finAmount = totalAmount;
                            decimal finRate = 1.0m;

                            if (!string.Equals(entityCurrency, finCurrency, StringComparison.OrdinalIgnoreCase))
                            {
                                if (_metalsService != null)
                                {
                                    var computedFinRate = await _metalsService.GetExchangeRateAsync(entityCurrency, finCurrency);
                                    if (computedFinRate.HasValue && computedFinRate.Value > 0)
                                    {
                                        finRate = computedFinRate.Value;
                                        finAmount = Math.Round(totalAmount * finRate, 2);
                                    }
                                }
                            }

                            finAcc.Balance -= finAmount;
                            await _accountRepo.UpdateAsync(finAcc);

                            var rateDesc = finRate != 1.0m ? $" (سعر التحويل: {finRate:G29} {finCurrency}/{entityCurrency})" : "";
                            var walletTx = new WalletTransaction
                            {
                                UserId = userId,
                                AccountId = finAcc.Id,
                                Amount = finAmount,
                                Currency = finAcc.Currency,
                                Type = "Withdrawal",
                                Title = $"شراء {entity.Name} ({dto.MetalWeightGrams.Value:G29} جم عيار {karat})",
                                Description = $"شراء أصل - {totalAmount:N2} {entityCurrency}{rateDesc}",
                                Tags = "asset_purchase,precious_metal",
                                TransactionDate = dto.MetalPurchaseDate ?? DateTime.UtcNow,
                                CreatedAt = DateTime.UtcNow
                            };
                            await _walletTxRepo.CreateAsync(walletTx);
                            await _walletTxRepo.SaveAsync();
                            linkedWalletTxId = walletTx.Id;
                        }
                    }

                    var initMetalTx = new AccountMetalTransaction
                    {
                        AccountId = entity.Id,
                        UserId = userId,
                        Type = "Buy",
                        Karat = karat,
                        WeightGrams = dto.MetalWeightGrams.Value,
                        PricePerGram = pricePerGram,
                        TotalAmount = totalAmount,
                        Currency = entity.Currency,
                        ExchangeRateToAccountCurrency = 1.0m,
                        FinancialAccountId = dto.InitialFinancialAccountId,
                        LinkedWalletTransactionId = linkedWalletTxId,
                        TransactionDate = dto.MetalPurchaseDate ?? DateTime.UtcNow,
                        Notes = "الرصيد الافتتاحي / Initial Purchase",
                        CreatedAt = DateTime.UtcNow
                    };

                    await _metalTxRepo.CreateAsync(initMetalTx);
                    await _metalTxRepo.SaveAsync();

                    await RefreshMetalAccountValuationAsync(entity);
                    await _accountRepo.UpdateAsync(entity);
                    await _accountRepo.SaveAsync();
                }

                var isAsset = !string.IsNullOrEmpty(entity.PropertyCategory) || entity.Type == "investment";
                if (isAsset)
                {
                    var hasExplicitPurchasePrice = dto.PurchasePrice.HasValue && dto.PurchasePrice.Value > 0;
                    decimal? purchasePrice = hasExplicitPurchasePrice ? dto.PurchasePrice!.Value : null;
                    entity.PurchasePrice = purchasePrice;
                    entity.HasExplicitPurchasePrice = hasExplicitPurchasePrice;
                    entity.PurchaseDate = hasExplicitPurchasePrice ? (dto.PurchaseDate ?? DateTime.UtcNow) : dto.PurchaseDate;
                    entity.LastValuationDate = dto.LastValuationDate ?? DateTime.UtcNow;

                    if (entity.PropertyCategory == "fund" || IsPhysicalOrBusinessAssetCategory(entity.PropertyCategory))
                    {
                        entity.TotalInvestedAmount = dto.TotalInvestedAmount ?? purchasePrice;
                    }

                    int? linkedWalletTxId = null;
                    decimal finRate = 1.0m;
                    decimal? finAmountRecorded = null;
                    string? fundedWalletName = null;

                    if (dto.InitialFinancialAccountId.HasValue)
                    {
                        if (!purchasePrice.HasValue || purchasePrice.Value <= 0)
                            throw new ArgumentException("A positive purchase amount is required when paying from a financial wallet.");

                        if (_walletTxRepo == null)
                            throw new InvalidOperationException("Wallet transaction repository is unavailable to process initial funding.");

                        var finAcc = await _accountRepo.GetAsync(
                            a => a.Id == dto.InitialFinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                            isTracking: true);

                        if (finAcc == null)
                            throw new InvalidOperationException("Selected financial account not found.");

                        if (!IsActiveAccount(finAcc))
                            throw new InvalidOperationException("Selected financial account is archived or inactive.");

                        if (!IsFinancialAccount(finAcc))
                            throw new InvalidOperationException("Initial funding account must be a liquid financial account (cash, bank, or e-wallet), not an asset, investment, or precious metal account.");

                        fundedWalletName = finAcc.Name;
                        var finCurrency = finAcc.Currency.Trim().ToUpperInvariant();
                        var entityCurrency = entity.Currency.Trim().ToUpperInvariant();
                        decimal finAmount = purchasePrice.Value;

                        if (string.Equals(entityCurrency, finCurrency, StringComparison.OrdinalIgnoreCase))
                        {
                            if (dto.ExchangeRate.HasValue && Math.Abs(dto.ExchangeRate.Value - 1.0m) > 0.0001m)
                                throw new InvalidOperationException($"Exchange rate must be 1.0 when asset and wallet currencies are both {entityCurrency}.");
                            finRate = 1.0m;
                            finAmount = purchasePrice.Value;
                        }
                        else if (dto.ExchangeRate.HasValue && dto.ExchangeRate.Value > 0)
                        {
                            if (_metalsService != null)
                            {
                                var liveRate = await _metalsService.GetExchangeRateAsync(entityCurrency, finCurrency);
                                if (liveRate.HasValue && liveRate.Value > 0 &&
                                    Math.Abs(dto.ExchangeRate.Value - liveRate.Value) / liveRate.Value > 0.15m)
                                {
                                    throw new InvalidOperationException($"Provided exchange rate ({dto.ExchangeRate.Value}) does not match current rate for {entityCurrency} -> {finCurrency} ({liveRate.Value}).");
                                }
                            }
                            finRate = dto.ExchangeRate.Value;
                            finAmount = Math.Round(purchasePrice.Value * finRate, 2);
                        }
                        else
                        {
                            if (_metalsService != null)
                            {
                                var computedFinRate = await _metalsService.GetExchangeRateAsync(entityCurrency, finCurrency);
                                if (computedFinRate.HasValue && computedFinRate.Value > 0)
                                {
                                    finRate = computedFinRate.Value;
                                    finAmount = Math.Round(purchasePrice.Value * finRate, 2);
                                }
                                else
                                {
                                    throw new InvalidOperationException($"Could not determine exchange rate between {entityCurrency} and {finCurrency}. Please provide an explicit exchange rate.");
                                }
                            }
                            else
                            {
                                throw new InvalidOperationException($"Exchange rate service is unavailable to convert from {entityCurrency} to {finCurrency}. Please provide an explicit exchange rate.");
                            }
                        }

                        if (finAmount <= 0)
                            throw new InvalidOperationException("Converted initial funding amount must be greater than zero.");

                        finAmountRecorded = finAmount;
                        finAcc.Balance -= finAmount;
                        await _accountRepo.UpdateAsync(finAcc);

                        var tagType = entity.PropertyCategory == "fund" ? "asset_transfer,asset_topup" :
                                      (entity.PropertyCategory == "business" ? "asset_capital,asset_inject" : "asset_purchase");

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmount,
                            Currency = finAcc.Currency,
                            ExchangeRate = finRate,
                            Type = "Withdrawal",
                            Title = entity.PropertyCategory == "fund" ? $"إيداع في {entity.Name}" :
                                    (entity.PropertyCategory == "business" ? $"رأس مال {entity.Name}" : $"شراء {entity.Name}"),
                            Description = "تحويل أصل - لا يُحسب كمصروف استهلاكي",
                            Tags = $"{tagType},asset_id:{entity.Id}",
                            TransactionDate = entity.PurchaseDate ?? DateTime.UtcNow,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }

                    if (_assetTxRepo != null)
                    {
                        if (dto.InitialFinancialAccountId.HasValue && purchasePrice.HasValue && purchasePrice.Value > 0)
                        {
                            var txType = entity.PropertyCategory == "fund" ? "TopUp" :
                                         (entity.PropertyCategory == "business" ? "AddCapital" : "Buy");

                            var initAssetTx = new AccountAssetTransaction
                            {
                                AccountId = entity.Id,
                                UserId = userId,
                                Type = txType,
                                Amount = purchasePrice.Value,
                                OldValue = null,
                                ExchangeRate = finRate,
                                FinancialAccountAmount = finAmountRecorded,
                                Currency = entity.Currency,
                                FinancialAccountCurrency = null,
                                TransactionDate = entity.PurchaseDate ?? DateTime.UtcNow,
                                Title = entity.PropertyCategory == "fund" ? $"إيداع افتتاحي - {entity.Name}" :
                                        (entity.PropertyCategory == "business" ? $"رأس مال افتتاحي - {entity.Name}" : $"شراء {entity.Name}"),
                                Notes = fundedWalletName != null ? $"تم الخصم من {fundedWalletName}" : "Initial Purchase",
                                FinancialAccountId = dto.InitialFinancialAccountId,
                                LinkedWalletTransactionId = linkedWalletTxId,
                                IsInitialFunding = true,
                                CreatedAt = DateTime.UtcNow
                            };
                            await _assetTxRepo.CreateAsync(initAssetTx);
                            await _assetTxRepo.SaveAsync();
                        }
                        else if (entity.Balance > 0)
                        {
                            var openingValTx = new AccountAssetTransaction
                            {
                                AccountId = entity.Id,
                                UserId = userId,
                                Type = "Valuation",
                                Amount = entity.Balance,
                                OldValue = null,
                                ExchangeRate = 1.0m,
                                Currency = entity.Currency,
                                TransactionDate = entity.LastValuationDate ?? DateTime.UtcNow,
                                Title = "تقييم افتتاحي",
                                Notes = hasExplicitPurchasePrice
                                    ? "أصل مملوك مسبقًا بتكلفة شراء مسجلة"
                                    : "أصل مملوك مسبقًا (قيمة تقديرية)",
                                CreatedAt = DateTime.UtcNow
                            };
                            await _assetTxRepo.CreateAsync(openingValTx);
                            await _assetTxRepo.SaveAsync();
                        }
                    }

                    await _accountRepo.UpdateAsync(entity);
                    await _accountRepo.SaveAsync();
                }

                if (!string.IsNullOrEmpty(entity.InstitutionId))
                {
                    entity.Institution = await _institutionRepo.GetAsync(i => i.Id == entity.InstitutionId);
                }

                if (dbTx != null)
                {
                    await _accountRepo.CommitTransactionAsync();
                    await dbTx.DisposeAsync();
                }

                return MapToDto(entity);
            }
            catch (Exception ex)
            {
                if (dbTx != null)
                {
                    await _accountRepo.RollbackTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                _logger.LogError(ex, "Error creating account for user {UserId}", userId);
                throw;
            }
        }

        public async Task<AccountDto?> UpdateAccountAsync(int id, string userId, UpdateAccountDto dto)
        {
            ValidateValuationPreferences(dto);
            ValidateFundAnnualYieldRate(dto.PropertyCategory, dto.AnnualYieldRate);
            var entity = await _accountRepo.GetAsync(
                filter: a => a.Id == id && a.UserId == userId && !a.IsDeleted,
                isTracking: true
            );

            if (entity == null) return null;

            if (string.Equals(entity.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(dto.Type, "certificate", StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException(
                    "A bank certificate cannot be converted to another account type.");
            }

            if (!string.Equals(entity.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                string.Equals(dto.Type, "certificate", StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException(
                    "An existing account cannot be converted into a bank certificate directly; use the certificate creation flow.");
            }

            if (string.Equals(entity.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                dto.Balance != entity.Balance)
            {
                throw new InvalidOperationException(
                    "Certificate principal balance cannot be modified directly through account edit.");
            }

            var wasCreditCard = string.Equals(entity.Type, "credit_card", StringComparison.OrdinalIgnoreCase);
            var isConvertingToCreditCard = !wasCreditCard &&
                string.Equals(dto.Type, "credit_card", StringComparison.OrdinalIgnoreCase);

            if (isConvertingToCreditCard)
            {
                ValidateCreditCardInputs(dto.Type, dto.Balance, dto.CreditLimit);
            }
            else if (wasCreditCard ||
                string.Equals(dto.Type, "credit_card", StringComparison.OrdinalIgnoreCase))
            {
                ValidateCreditCardInputs(dto.Type, entity.Balance, dto.CreditLimit);
                if (dto.Balance != entity.Balance)
                {
                    throw new InvalidOperationException(
                        "Credit card debt cannot be modified directly through account edit; record a transaction or repayment instead.");
                }
            }

            var validatedDefaultPaymentAccountId = await ValidateDefaultPaymentAccountAsync(
                userId,
                dto.Type,
                dto.DefaultPaymentAccountId,
                selfAccountId: id);

            var previousLiquidBalance = CreditCardService.IsLiquidPaymentAccount(entity)
                ? entity.Balance
                : (decimal?)null;
            var previousCurrency = entity.Currency;

            await EnsureDefaultAccountAsync(userId);

            if (dto.IsMain && !entity.IsMain)
            {
                var others = await _accountRepo.GetAllAsync(a => a.UserId == userId && a.Id != id && a.IsMain && !a.IsDeleted);
                foreach (var acc in others)
                {
                    acc.IsMain = false;
                    await _accountRepo.UpdateAsync(acc);
                }
            }

            var (institutionId, eWalletProvider) = NormalizeProviderFields(
                dto.Type,
                dto.InstitutionId,
                dto.EWalletProvider);

            entity.Name = dto.Name.Trim();
            entity.Type = dto.Type.ToLowerInvariant();
            entity.Currency = string.IsNullOrWhiteSpace(dto.Currency) ? "EGP" : dto.Currency.ToUpperInvariant();
            if (isConvertingToCreditCard)
            {
                entity.Balance = dto.Balance;
                entity.CreditBalanceConfirmed = dto.CreditBalanceConfirmed;
            }
            else if (!IsMetalAccount(entity.Type) &&
                !string.Equals(entity.Type, "credit_card", StringComparison.OrdinalIgnoreCase))
            {
                entity.Balance = dto.Balance;
            }
            entity.InstitutionId = institutionId;
            entity.AccountNumber = dto.AccountNumber;
            entity.IconCode = dto.IconCode;
            entity.IsMain = dto.IsMain || entity.IsMain;
            entity.ExcludeFromTotal = dto.ExcludeFromTotal;
            entity.NotificationMethod = dto.NotificationMethod;
            entity.CardNumbersJson = dto.CardNumbersJson;
            entity.ReceiveAtmWithdrawals = dto.ReceiveAtmWithdrawals;
            entity.CreditLimit = dto.CreditLimit;
            entity.BillingDay = dto.BillingDay;
            entity.DueDay = dto.DueDay;
            entity.MinPaymentPercentage = dto.MinPaymentPercentage;
            entity.DefaultPaymentAccountId = validatedDefaultPaymentAccountId;
            entity.EWalletProvider = eWalletProvider;
            entity.AutoAddInstapayFee = dto.AutoAddInstapayFee;
            entity.MetalKarat = dto.MetalKarat;
            entity.AutoUpdateMetalPrice = dto.AutoUpdateMetalPrice;
            entity.UseManualSellingPrice = dto.UseManualSellingPrice;
            entity.ManualSellingPricePerGram = dto.ManualSellingPricePerGram;
            entity.PropertyCategory = dto.PropertyCategory;
            entity.InvestmentPlatform = dto.InvestmentPlatform;
            entity.TotalInvestedAmount = dto.TotalInvestedAmount;
            if (dto.PurchasePrice.HasValue && dto.PurchasePrice.Value > 0)
            {
                entity.PurchasePrice = dto.PurchasePrice.Value;
                entity.HasExplicitPurchasePrice = true;
            }
            if (dto.PurchaseDate.HasValue) entity.PurchaseDate = dto.PurchaseDate;
            if (dto.LastValuationDate.HasValue) entity.LastValuationDate = dto.LastValuationDate;
            var previousReminder = entity.ReminderFrequency;
            entity.AnnualYieldRate = dto.AnnualYieldRate;
            entity.AutoEstimateValue = dto.AutoEstimateValue;
            entity.EstimateRateYearly = dto.EstimateRateYearly;
            entity.EstimateDirection = dto.EstimateDirection;
            entity.ReminderFrequency = dto.ReminderFrequency;
            if (!string.IsNullOrEmpty(dto.ReminderFrequency) &&
                dto.ReminderFrequency != "never" &&
                !string.Equals(previousReminder, dto.ReminderFrequency, StringComparison.OrdinalIgnoreCase))
            {
                entity.AssetReminderConfiguredAt = DateTime.UtcNow;
            }
            else if (dto.ReminderFrequency == "never")
            {
                entity.AssetReminderConfiguredAt = null;
            }
            entity.TargetSavingsGoal = dto.TargetSavingsGoal;
            entity.Note = dto.Note;
            entity.UpdatedAt = DateTime.UtcNow;

            if (IsMetalAccount(entity.Type))
            {
                await RefreshMetalAccountValuationAsync(entity);
            }

            var adjustmentDelta = previousLiquidBalance.HasValue &&
                CreditCardService.IsLiquidPaymentAccount(entity)
                ? entity.Balance - previousLiquidBalance.Value
                : 0m;
            if (adjustmentDelta != 0m &&
                !string.Equals(previousCurrency, entity.Currency, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Change the account currency and balance in separate steps.");

            Account? adjustmentSource = null;
            if (adjustmentDelta != 0m && dto.InitialFinancialAccountId.HasValue &&
                CreditCardService.IsLiquidPaymentAccount(entity))
            {
                if (adjustmentDelta < 0m || dto.InitialFinancialAccountId.Value == entity.Id)
                    throw new InvalidOperationException("Only a positive balance adjustment can be funded by another account.");
                adjustmentSource = await _accountRepo.GetAsync(
                    a => a.Id == dto.InitialFinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: true);
                if (adjustmentSource == null || !CreditCardService.IsLiquidPaymentAccount(adjustmentSource))
                    throw new InvalidOperationException("The adjustment source must be an active cash, bank, or e-wallet account.");
                if (!string.Equals(adjustmentSource.Currency, entity.Currency, StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Balance transfers require accounts in the same currency.");
                if (adjustmentSource.Balance < adjustmentDelta)
                    throw new InvalidOperationException("The source account has insufficient balance for this adjustment.");
            }

            var adjustmentTransaction = adjustmentDelta != 0m && _walletTxRepo != null
                ? await _accountRepo.BeginTransactionAsync()
                : null;
            try
            {
                await _accountRepo.UpdateAsync(entity);
                await _accountRepo.SaveAsync();
                if (adjustmentDelta != 0m && _walletTxRepo != null)
                {
                    if (adjustmentSource != null)
                    {
                        adjustmentSource.Balance -= adjustmentDelta;
                        await _accountRepo.UpdateAsync(adjustmentSource);
                        await _accountRepo.SaveAsync();
                    }
                    var now = DateTime.UtcNow;
                    await _walletTxRepo.CreateAsync(new WalletTransaction
                    {
                        UserId = userId,
                        AccountId = adjustmentSource?.Id ?? entity.Id,
                        ToAccountId = adjustmentSource == null ? null : entity.Id,
                        Amount = Math.Abs(adjustmentDelta),
                        DestinationAmount = adjustmentSource == null ? null : adjustmentDelta,
                        Currency = entity.Currency,
                        Type = adjustmentSource != null ? "Transfer" : adjustmentDelta > 0m ? "Deposit" : "Withdrawal",
                        Title = "Balance Adjustment",
                        Tags = "balance_adjustment",
                        TransactionDate = now,
                        CreatedAt = now
                    });
                    await _walletTxRepo.SaveAsync();
                    if (adjustmentTransaction != null)
                        await _accountRepo.CommitTransactionAsync();
                }
            }
            catch
            {
                if (adjustmentTransaction != null)
                    await _accountRepo.RollbackTransactionAsync();
                throw;
            }
            finally
            {
                if (adjustmentTransaction != null)
                    await adjustmentTransaction.DisposeAsync();
            }

            if (!string.IsNullOrEmpty(entity.InstitutionId))
            {
                entity.Institution = await _institutionRepo.GetAsync(i => i.Id == entity.InstitutionId);
            }

            return MapToDto(entity);
        }

        public async Task<bool> DeleteAccountAsync(int id, string userId)
        {
            var entity = await _accountRepo.GetAsync(
                filter: a => a.Id == id && a.UserId == userId && !a.IsDeleted,
                isTracking: true
            );

            if (entity == null) return false;

            await EnsureDefaultAccountAsync(userId);

            if (entity.IsMain)
                throw new InvalidOperationException("The default account cannot be deleted.");

            entity.IsDeleted = true;
            entity.UpdatedAt = DateTime.UtcNow;

            // Also soft delete metal transactions
            if (IsMetalAccount(entity.Type) && _metalTxRepo != null)
            {
                var txs = await _metalTxRepo.GetAllAsync(t => t.AccountId == id && !t.IsDeleted, isTracking: true);
                foreach (var tx in txs)
                {
                    tx.IsDeleted = true;
                    tx.UpdatedAt = DateTime.UtcNow;
                    await _metalTxRepo.UpdateAsync(tx);
                }
                await _metalTxRepo.SaveAsync();
            }

            await _accountRepo.UpdateAsync(entity);
            await _accountRepo.SaveAsync();
            return true;
        }

        public async Task<TotalWealthSummaryDto> GetTotalWealthSummaryAsync(string userId)
        {
            const string baseCurrency = "EGP";
            var accounts = await _accountRepo.GetAllAsync(
                filter: a => a.UserId == userId && !a.IsDeleted && !a.ExcludeFromTotal &&
                             (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active" ||
                              (a.Type == "portfolio" && a.Status == "archived") ||
                              (a.Type == "certificate" && a.Status == "matured")),
                isTracking: true
            );

            var rateCache = new Dictionary<string, decimal?>(StringComparer.OrdinalIgnoreCase);
            var unconvertedCurrencies = new List<string>();
            decimal liquid = 0m;
            decimal assets = 0m;
            decimal debt = 0m;

            async Task<decimal?> ResolveRateToBaseAsync(string? currency)
            {
                var normalized = string.IsNullOrWhiteSpace(currency)
                    ? baseCurrency
                    : currency.Trim().ToUpperInvariant();
                if (string.Equals(normalized, baseCurrency, StringComparison.OrdinalIgnoreCase))
                {
                    return 1.0m;
                }

                if (rateCache.TryGetValue(normalized, out var cachedRate))
                {
                    return cachedRate;
                }

                decimal? fetchedRate = await ResolveCurrencyPairRateAsync(normalized, baseCurrency);

                rateCache[normalized] = fetchedRate;
                return fetchedRate;
            }

            var allPortfolioPositions = _portfolioPositionRepo != null
                ? await _portfolioPositionRepo.GetAllAsync(
                    p => p.UserId == userId && !p.IsDeleted && (p.Quantity > 0 || (p.IsQuantityUnknown && p.ManualMarketValue > 0)))
                : new List<PortfolioPosition>();
            var portfolioPositionsByAccount = allPortfolioPositions
                .GroupBy(p => p.PortfolioAccountId)
                .ToDictionary(g => g.Key, g => g.ToList());

            foreach (var acc in accounts)
            {
                var type = acc.Type.ToLowerInvariant();
                if (IsMetalAccount(type))
                {
                    await RefreshMetalAccountValuationAsync(acc);
                }

                var accCurrency = string.IsNullOrWhiteSpace(acc.Currency)
                    ? baseCurrency
                    : acc.Currency.Trim().ToUpperInvariant();
                if (type == "portfolio")
                {
                    // Convert portfolio cash in acc.Currency -> baseCurrency
                    var cashRate = await ResolveRateToBaseAsync(accCurrency);
                    if (cashRate.HasValue && cashRate.Value > 0)
                    {
                        assets += Math.Round(acc.Balance * cashRate.Value, 2, MidpointRounding.AwayFromZero);
                    }
                    else if (acc.Balance != 0 && !unconvertedCurrencies.Contains(accCurrency, StringComparer.OrdinalIgnoreCase))
                    {
                        unconvertedCurrencies.Add(accCurrency);
                    }

                    // Convert each position independently from its own p.Currency -> baseCurrency
                    if (portfolioPositionsByAccount.TryGetValue(acc.Id, out var posList))
                    {
                        foreach (var pos in posList)
                        {
                            var posCurr = string.IsNullOrWhiteSpace(pos.Currency)
                                ? accCurrency
                                : pos.Currency.Trim().ToUpperInvariant();
                            var nativeVal = ComputePositionNativeMarketValue(pos);
                            if (!nativeVal.HasValue)
                            {
                                var tag = $"{pos.Symbol} (unpriced)";
                                if (!unconvertedCurrencies.Contains(tag, StringComparer.OrdinalIgnoreCase))
                                    unconvertedCurrencies.Add(tag);
                                continue;
                            }
                            var posRate = await ResolveRateToBaseAsync(posCurr);
                            if (posRate.HasValue && posRate.Value > 0)
                            {
                                assets += Math.Round(nativeVal.Value * posRate.Value, 2, MidpointRounding.AwayFromZero);
                            }
                            else if (!unconvertedCurrencies.Contains(posCurr, StringComparer.OrdinalIgnoreCase))
                            {
                                unconvertedCurrencies.Add(posCurr);
                            }
                        }
                    }
                    continue;
                }

                var rateToBase = await ResolveRateToBaseAsync(accCurrency);
                if (!rateToBase.HasValue || rateToBase.Value <= 0)
                {
                    if (!unconvertedCurrencies.Contains(accCurrency, StringComparer.OrdinalIgnoreCase))
                    {
                        unconvertedCurrencies.Add(accCurrency);
                    }
                    continue;
                }

                var rawValue = type switch
                {
                    "credit_card" => acc.Balance,
                    "investment" or "certificate" => Math.Max(0m, acc.Balance + acc.PendingCapitalAdjustment),
                    _ => acc.Balance
                };
                var convertedValue = Math.Round(rawValue * rateToBase.Value, 2, MidpointRounding.AwayFromZero);

                if (type == "credit_card")
                {
                    debt += convertedValue;
                }
                else if (IsMetalAccount(type) || type is "investment" or "certificate" or "savings")
                {
                    assets += convertedValue;
                }
                else
                {
                    liquid += convertedValue;
                }
            }

            await _accountRepo.SaveAsync();

            // Include direct cash contributed to independent SavingsGoals (never linked certificates/gold).
            if (_savingsGoalRepo != null)
            {
                var goals = await _savingsGoalRepo.GetAllAsync(
                    g => g.UserId == userId && !g.IsDeleted && g.ContributedAmount > 0m,
                    isTracking: false);
                foreach (var g in goals)
                {
                    var gCurr = string.IsNullOrWhiteSpace(g.Currency)
                        ? baseCurrency
                        : g.Currency.Trim().ToUpperInvariant();
                    var gRate = await ResolveRateToBaseAsync(gCurr);
                    if (gRate.HasValue && gRate.Value > 0m)
                    {
                        assets += Math.Round(g.ContributedAmount * gRate.Value, 2, MidpointRounding.AwayFromZero);
                    }
                    else if (!unconvertedCurrencies.Contains(gCurr, StringComparer.OrdinalIgnoreCase))
                    {
                        unconvertedCurrencies.Add(gCurr);
                    }
                }
            }

            var summary = new TotalWealthSummaryDto
            {
                NetWorth = (liquid + assets) - debt,
                TotalLiquidBalance = liquid,
                TotalAssetsValue = assets,
                TotalDebtsAndCredit = debt,
                AccountsCount = accounts.Count,
                BaseCurrency = baseCurrency,
                ConversionStatus = unconvertedCurrencies.Count == 0 ? "complete" : "partial",
                UnconvertedCurrencies = unconvertedCurrencies
            };

            await UpsertDailyWealthSnapshotAsync(userId, summary);
            return summary;
        }

        private async Task UpsertDailyWealthSnapshotAsync(string userId, TotalWealthSummaryDto summary)
        {
            if (_wealthSnapshotRepo == null || string.IsNullOrWhiteSpace(userId)) return;
            try
            {
                var today = DateTime.UtcNow.Date;
                var existing = await _wealthSnapshotRepo.GetAsync(
                    s => s.UserId == userId && s.SnapshotDate == today);
                var unconvertedJson = summary.UnconvertedCurrencies.Count > 0
                    ? System.Text.Json.JsonSerializer.Serialize(summary.UnconvertedCurrencies)
                    : null;

                if (existing == null)
                {
                    await _wealthSnapshotRepo.CreateAsync(new WealthSnapshot
                    {
                        UserId = userId,
                        SnapshotDate = today,
                        BaseCurrency = summary.BaseCurrency,
                        NetWorth = summary.NetWorth,
                        TotalLiquidBalance = summary.TotalLiquidBalance,
                        TotalAssetsValue = summary.TotalAssetsValue,
                        TotalDebtsAndCredit = summary.TotalDebtsAndCredit,
                        ConversionStatus = summary.ConversionStatus,
                        UnconvertedCurrenciesJson = unconvertedJson,
                        CreatedAt = DateTime.UtcNow,
                        UpdatedAt = DateTime.UtcNow
                    });
                }
                else
                {
                    existing.BaseCurrency = summary.BaseCurrency;
                    existing.NetWorth = summary.NetWorth;
                    existing.TotalLiquidBalance = summary.TotalLiquidBalance;
                    existing.TotalAssetsValue = summary.TotalAssetsValue;
                    existing.TotalDebtsAndCredit = summary.TotalDebtsAndCredit;
                    existing.ConversionStatus = summary.ConversionStatus;
                    existing.UnconvertedCurrenciesJson = unconvertedJson;
                    existing.UpdatedAt = DateTime.UtcNow;
                    await _wealthSnapshotRepo.UpdateAsync(existing);
                }

                await _wealthSnapshotRepo.SaveAsync();
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Failed to persist daily wealth snapshot for user {UserId}", userId);
            }
        }

        public async Task<WealthHistoryDto> GetWealthHistoryAsync(string userId, string range = "1M")
        {
            const string baseCurrency = "EGP";
            var normalizedRange = string.IsNullOrWhiteSpace(range)
                ? "1M"
                : range.Trim().ToUpperInvariant();
            if (normalizedRange is not ("1M" or "3M" or "1Y" or "ALL"))
            {
                throw new ArgumentException("Unsupported wealth history range. Expected 1M, 3M, 1Y, or ALL.");
            }

            var accounts = await _accountRepo.GetAllIgnoringFiltersAsync(
                filter: a => a.UserId == userId && !a.ExcludeFromTotal,
                isTracking: false);

            var goals = _savingsGoalRepo != null
                ? await _savingsGoalRepo.GetAllAsync(g => g.UserId == userId && !g.IsDeleted, isTracking: false)
                : new List<SavingsGoal>();

            if (accounts.Count == 0 && goals.Count == 0)
            {
                return new WealthHistoryDto
                {
                    Range = normalizedRange,
                    BaseCurrency = baseCurrency,
                    HasHistory = false
                };
            }

            var allWalletTxs = _walletTxRepo != null
                ? await _walletTxRepo.GetAllAsync(t => t.UserId == userId, isTracking: false)
                : new List<WalletTransaction>();
            var walletTxs = allWalletTxs.Where(t => !t.IsDeleted).ToList();

            var allAssetTxs = _assetTxRepo != null
                ? await _assetTxRepo.GetAllAsync(t => t.UserId == userId, isTracking: false)
                : new List<AccountAssetTransaction>();
            var assetTxs = allAssetTxs.Where(t => !t.IsDeleted).ToList();

            var allMetalTxs = _metalTxRepo != null
                ? await _metalTxRepo.GetAllAsync(t => t.UserId == userId, isTracking: false)
                : new List<AccountMetalTransaction>();
            var metalTxs = allMetalTxs.Where(t => !t.IsDeleted).ToList();

            var metalSnapshots = _metalSnapshotRepo != null
                ? await _metalSnapshotRepo.GetAllAsync(s => s.UserId == userId, isTracking: false)
                : new List<AccountMetalValuationSnapshot>();
            var portfolioPositions = _portfolioPositionRepo != null
                ? await _portfolioPositionRepo.GetAllAsync(p => p.UserId == userId && !p.IsDeleted, isTracking: false)
                : new List<PortfolioPosition>();
            var allPortfolioTxs = _portfolioTxRepo != null
                ? await _portfolioTxRepo.GetAllAsync(t => t.UserId == userId, isTracking: false)
                : new List<PortfolioTransaction>();
            var portfolioTxs = allPortfolioTxs.Where(t => !t.IsDeleted).ToList();

            var allGoalTxs = _savingsGoalTxRepo != null
                ? await _savingsGoalTxRepo.GetAllAsync(t => t.UserId == userId, isTracking: false)
                : new List<SavingsGoalTransaction>();
            var goalTxs = allGoalTxs.Where(t => !t.IsDeleted).ToList();

            var snapshots = _wealthSnapshotRepo != null
                ? await _wealthSnapshotRepo.GetAllAsync(s => s.UserId == userId, isTracking: false)
                : new List<WealthSnapshot>();

            var endDate = DateTime.UtcNow.Date;
            var allDates = new List<DateTime>();
            allDates.AddRange(accounts.Select(a => a.CreatedAt.Date));
            allDates.AddRange(goals.Select(g => g.CreatedAt.Date));
            allDates.AddRange(walletTxs.Select(t => t.TransactionDate.Date));
            allDates.AddRange(assetTxs.Select(t => t.TransactionDate.Date));
            allDates.AddRange(metalTxs.Select(t => t.TransactionDate.Date));
            allDates.AddRange(metalSnapshots.Select(s => s.RecordedAt.Date));
            allDates.AddRange(portfolioTxs.Select(t => t.TransactionDate.Date));
            allDates.AddRange(goalTxs.Select(t => t.Date.Date));
            allDates.AddRange(snapshots.Select(s => s.SnapshotDate.Date));

            var earliestDate = allDates.Count > 0 ? allDates.Min() : endDate;
            if (earliestDate > endDate) earliestDate = endDate;

            var windowStart = normalizedRange switch
            {
                "1M" => endDate.AddDays(-29),
                "3M" => endDate.AddDays(-89),
                "1Y" => endDate.AddDays(-364),
                _ => earliestDate
            };
            var fromDate = windowStart < earliestDate ? earliestDate : windowStart;

            var eventDates = new HashSet<DateTime> { fromDate, endDate };
            foreach (var d in allDates)
            {
                if (d >= fromDate && d <= endDate) eventDates.Add(d);
            }

            var evalDates = BuildEvaluationDates(fromDate, endDate, eventDates);

            // Load historical FX rates from DailyExchangeRateHistory
            var dailyFxMap = new Dictionary<(string Currency, DateTime Date), decimal>();
            if (_dailyFxRepo != null)
            {
                var fxRows = await _dailyFxRepo.GetAllAsync(
                    h => h.RateDate >= fromDate && h.RateDate <= endDate,
                    isTracking: false);
                foreach (var r in fxRows)
                {
                    if (r.ExchangeRateToEgp > 0m)
                    {
                        dailyFxMap[(r.CurrencyCode.Trim().ToUpperInvariant(), r.RateDate.Date)] = r.ExchangeRateToEgp;
                    }
                }
            }

            // Live FX cache for today (endDate) — identical to GetTotalWealthSummaryAsync
            var liveRateCache = new Dictionary<string, decimal?>(StringComparer.OrdinalIgnoreCase);
            async Task<decimal?> ResolveLiveRateAsync(string curr)
            {
                var norm = string.IsNullOrWhiteSpace(curr) ? baseCurrency : curr.Trim().ToUpperInvariant();
                if (string.Equals(norm, baseCurrency, StringComparison.OrdinalIgnoreCase)) return 1.0m;
                if (liveRateCache.TryGetValue(norm, out var cached)) return cached;
                var rate = await ResolveCurrencyPairRateAsync(norm, baseCurrency);
                liveRateCache[norm] = rate;
                return rate;
            }

            // Preload MarketHistoryPointCache for portfolio positions
            var marketPriceMap = new Dictionary<(string Symbol, string Market, DateTime Day), (decimal Price, DateTime Ts)>();
            if (_marketHistoryRepo != null && portfolioPositions.Count > 0)
            {
                var symbols = portfolioPositions.Select(p => p.Symbol).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
                var histRows = await _marketHistoryRepo.GetAllAsync(
                    m => symbols.Contains(m.Symbol) && m.PointDateUtc >= fromDate && m.PointDateUtc <= endDate,
                    isTracking: false);
                foreach (var m in histRows)
                {
                    if (m.Price <= 0m) continue;
                    var key = (m.Symbol.Trim().ToUpperInvariant(), m.Market.Trim().ToUpperInvariant(), m.PointDateUtc.Date);
                    if (!marketPriceMap.TryGetValue(key, out var existing) || m.TimestampUtc >= existing.Ts)
                    {
                        marketPriceMap[key] = (m.Price, m.TimestampUtc);
                    }
                }
            }

            // Preload historical metal prices if service is available
            var metalHistPrices = new Dictionary<(string MetalType, string Currency, DateTime Day), decimal>();
            var metalAccounts = accounts.Where(a => IsMetalAccount(a.Type.ToLowerInvariant())).ToList();
            if (_historicalMetalsService != null && metalAccounts.Any(a => a.AutoUpdateMetalPrice && !a.UseManualSellingPrice))
            {
                var pairs = metalAccounts
                    .Where(a => a.AutoUpdateMetalPrice && !a.UseManualSellingPrice)
                    .Select(a => (Type: a.Type.ToLowerInvariant(), Curr: string.IsNullOrWhiteSpace(a.Currency) ? baseCurrency : a.Currency.Trim().ToUpperInvariant()))
                    .Distinct()
                    .ToList();
                foreach (var pair in pairs)
                {
                    try
                    {
                        var prices = await _historicalMetalsService.GetPricesAsync(pair.Type, pair.Curr, fromDate);
                        foreach (var p in prices)
                        {
                            var perGram24 = p.UsdPerOunce / 31.1034768m * p.UsdToCurrency;
                            if (perGram24 > 0m)
                            {
                                metalHistPrices[(pair.Type, pair.Curr, p.Date.Date)] = perGram24;
                            }
                        }
                    }
                    catch
                    {
                        // Historical metal service unavailable; rely on snapshots or mark partial
                    }
                }
            }

            // Group ledgers for fast O(1) lookup per account/goal
            var accountById = accounts.ToDictionary(a => a.Id);
            var walletTxsByAcc = new Dictionary<int, List<WalletTransaction>>();
            foreach (var tx in walletTxs)
            {
                if (tx.AccountId.HasValue)
                {
                    if (!walletTxsByAcc.TryGetValue(tx.AccountId.Value, out var list))
                    {
                        list = new List<WalletTransaction>();
                        walletTxsByAcc[tx.AccountId.Value] = list;
                    }
                    list.Add(tx);
                }
                if (tx.ToAccountId.HasValue && tx.ToAccountId != tx.AccountId)
                {
                    if (!walletTxsByAcc.TryGetValue(tx.ToAccountId.Value, out var list))
                    {
                        list = new List<WalletTransaction>();
                        walletTxsByAcc[tx.ToAccountId.Value] = list;
                    }
                    list.Add(tx);
                }
            }

            var assetTxsByAcc = assetTxs.GroupBy(t => t.AccountId).ToDictionary(g => g.Key, g => g.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id).ToList());
            var metalTxsByAcc = metalTxs.GroupBy(t => t.AccountId).ToDictionary(g => g.Key, g => g.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id).ToList());
            var metalSnapsByAcc = metalSnapshots.GroupBy(s => s.AccountId).ToDictionary(
                g => g.Key,
                g => g.GroupBy(s => s.RecordedAt.Date).ToDictionary(d => d.Key, d => d.OrderByDescending(x => x.RecordedAt).ThenByDescending(x => x.Id).First()));
            var positionsByAcc = portfolioPositions.GroupBy(p => p.PortfolioAccountId).ToDictionary(g => g.Key, g => g.ToList());
            var portfolioTxsByAcc = portfolioTxs.GroupBy(t => t.PortfolioAccountId).ToDictionary(g => g.Key, g => g.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id).ToList());
            var goalTxsByGoal = goalTxs.GroupBy(t => t.SavingsGoalId).ToDictionary(g => g.Key, g => g.OrderBy(t => t.Date).ThenBy(t => t.Id).ToList());
            var snapshotsByDate = snapshots.GroupBy(s => s.SnapshotDate.Date).ToDictionary(g => g.Key, g => g.OrderByDescending(s => s.UpdatedAt).First());

            // Track per-day mutation timestamps (including soft-deleted rows) so a later-day transaction
            // never invalidates an earlier day's valid WealthSnapshot, while backdated edits/deletes do.
            var mutationsByDay = new List<(DateTime EffectiveDay, DateTime MutatedAtUtc)>();
            foreach (var t in allWalletTxs) mutationsByDay.Add((t.TransactionDate.Date, t.UpdatedAt ?? t.CreatedAt));
            foreach (var t in allAssetTxs) mutationsByDay.Add((t.TransactionDate.Date, t.UpdatedAt ?? t.CreatedAt));
            foreach (var t in allMetalTxs) mutationsByDay.Add((t.TransactionDate.Date, t.UpdatedAt ?? t.CreatedAt));
            foreach (var t in allPortfolioTxs) mutationsByDay.Add((t.TransactionDate.Date, t.UpdatedAt));
            foreach (var t in allGoalTxs) mutationsByDay.Add((t.Date.Date, t.CreatedAt));
            foreach (var acc in accounts)
            {
                if (acc.IsDeleted || !string.IsNullOrWhiteSpace(acc.Status) && !acc.Status.Equals("active", StringComparison.OrdinalIgnoreCase))
                {
                    var effDate = (acc.SoldDate ?? acc.ArchivedAt ?? acc.UpdatedAt ?? acc.CreatedAt).Date;
                    mutationsByDay.Add((effDate, acc.UpdatedAt ?? acc.CreatedAt));
                }
            }

            bool HasMutationAffectingDay(DateTime day, DateTime snapshotUpdatedAtUtc) =>
                mutationsByDay.Any(m => m.EffectiveDay <= day && m.MutatedAtUtc > snapshotUpdatedAtUtc);

            // Compute start and end dates per account and goal
            var accountStartDates = new Dictionary<int, DateTime>();
            var accountEndDates = new Dictionary<int, DateTime?>();
            foreach (var acc in accounts)
            {
                var d = acc.CreatedAt.Date;
                if (walletTxsByAcc.TryGetValue(acc.Id, out var wList) && wList.Count > 0)
                    d = MinDate(d, wList.Min(t => t.TransactionDate.Date));
                if (assetTxsByAcc.TryGetValue(acc.Id, out var aList) && aList.Count > 0)
                    d = MinDate(d, aList.Min(t => t.TransactionDate.Date));
                if (metalTxsByAcc.TryGetValue(acc.Id, out var mList) && mList.Count > 0)
                    d = MinDate(d, mList.Min(t => t.TransactionDate.Date));
                if (portfolioTxsByAcc.TryGetValue(acc.Id, out var pList) && pList.Count > 0)
                    d = MinDate(d, pList.Min(t => t.TransactionDate.Date));
                accountStartDates[acc.Id] = d;

                var isCurrentlyIncluded = !acc.IsDeleted &&
                    (string.IsNullOrWhiteSpace(acc.Status) || acc.Status == "active" ||
                     (acc.Type == "portfolio" && acc.Status == "archived") ||
                     (acc.Type == "certificate" && acc.Status == "matured"));
                if (isCurrentlyIncluded)
                {
                    accountEndDates[acc.Id] = null;
                }
                else if (acc.IsDeleted)
                {
                    accountEndDates[acc.Id] = (acc.UpdatedAt ?? acc.CreatedAt).Date;
                }
                else
                {
                    accountEndDates[acc.Id] = (acc.SoldDate ?? acc.ArchivedAt ?? acc.UpdatedAt ?? acc.CreatedAt).Date;
                }
            }

            var goalStartDates = new Dictionary<int, DateTime>();
            foreach (var g in goals)
            {
                var d = g.CreatedAt.Date;
                if (goalTxsByGoal.TryGetValue(g.Id, out var gList) && gList.Count > 0)
                    d = MinDate(d, gList.Min(t => t.Date.Date));
                goalStartDates[g.Id] = d;
            }

            var points = new List<WealthHistoryPointDto>(evalDates.Count);
            var allPartialReasons = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var allUnconverted = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            foreach (var day in evalDates)
            {
                var isToday = day == endDate;
                decimal liquid = 0m;
                decimal assets = 0m;
                decimal debt = 0m;
                var pointUnconverted = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                var pointPartial = false;

                async Task<decimal?> ResolveRateOnDayAsync(string curr)
                {
                    var norm = string.IsNullOrWhiteSpace(curr) ? baseCurrency : curr.Trim().ToUpperInvariant();
                    if (string.Equals(norm, baseCurrency, StringComparison.OrdinalIgnoreCase)) return 1.0m;
                    if (isToday)
                    {
                        var live = await ResolveLiveRateAsync(norm);
                        if (!live.HasValue || live.Value <= 0m)
                        {
                            pointPartial = true;
                            pointUnconverted.Add(norm);
                            allPartialReasons.Add("missing_live_fx");
                            return null;
                        }
                        return live.Value;
                    }

                    if (dailyFxMap.TryGetValue((norm, day), out var histRate) && histRate > 0m)
                    {
                        return histRate;
                    }

                    pointPartial = true;
                    pointUnconverted.Add(norm);
                    allPartialReasons.Add("missing_historical_fx");
                    return null;
                }

                foreach (var acc in accounts)
                {
                    if (day < accountStartDates[acc.Id]) continue;
                    var accEnd = accountEndDates[acc.Id];
                    if (accEnd.HasValue && day >= accEnd.Value) continue;

                    var type = acc.Type.ToLowerInvariant();
                    var accCurr = string.IsNullOrWhiteSpace(acc.Currency) ? baseCurrency : acc.Currency.Trim().ToUpperInvariant();

                    if (type == "portfolio")
                    {
                        var cashVal = isToday
                            ? acc.Balance
                            : ReplayPortfolioCashOnDay(acc, portfolioTxsByAcc.GetValueOrDefault(acc.Id), day);
                        if (cashVal != 0m)
                        {
                            var cashRate = await ResolveRateOnDayAsync(accCurr);
                            if (cashRate.HasValue)
                            {
                                assets += Math.Round(cashVal * cashRate.Value, 2, MidpointRounding.AwayFromZero);
                            }
                        }

                        if (positionsByAcc.TryGetValue(acc.Id, out var posList))
                        {
                            var portTxs = portfolioTxsByAcc.GetValueOrDefault(acc.Id);
                            foreach (var pos in posList)
                            {
                                var posCurr = string.IsNullOrWhiteSpace(pos.Currency) ? accCurr : pos.Currency.Trim().ToUpperInvariant();
                                decimal? nativeVal;
                                if (isToday)
                                {
                                    nativeVal = ComputePositionNativeMarketValue(pos);
                                }
                                else
                                {
                                    nativeVal = ComputeHistoricalPositionNativeValue(pos, portTxs, marketPriceMap, day);
                                }

                                if (!nativeVal.HasValue)
                                {
                                    if (isToday && (pos.Quantity > 0m || (pos.IsQuantityUnknown && pos.ManualMarketValue > 0m)))
                                    {
                                        pointPartial = true;
                                        allPartialReasons.Add("missing_live_valuation");
                                    }
                                    else if (!isToday && HasPositionQuantityOnDay(pos, portTxs, day))
                                    {
                                        pointPartial = true;
                                        allPartialReasons.Add("missing_historical_valuation");
                                    }
                                    continue;
                                }

                                var posRate = await ResolveRateOnDayAsync(posCurr);
                                if (posRate.HasValue)
                                {
                                    assets += Math.Round(nativeVal.Value * posRate.Value, 2, MidpointRounding.AwayFromZero);
                                }
                            }
                        }
                        continue;
                    }

                    decimal? rawValue;
                    if (isToday)
                    {
                        rawValue = type switch
                        {
                            "credit_card" => acc.Balance,
                            "investment" or "certificate" => Math.Max(0m, acc.Balance + acc.PendingCapitalAdjustment),
                            _ => acc.Balance
                        };
                    }
                    else if (IsMetalAccount(type))
                    {
                        rawValue = ComputeHistoricalMetalValue(
                            acc,
                            metalTxsByAcc.GetValueOrDefault(acc.Id),
                            metalSnapsByAcc.GetValueOrDefault(acc.Id),
                            metalHistPrices,
                            accCurr,
                            day);
                        if (!rawValue.HasValue)
                        {
                            pointPartial = true;
                            allPartialReasons.Add("missing_historical_valuation");
                            continue;
                        }
                    }
                    else if (type == "investment")
                    {
                        rawValue = ComputeHistoricalInvestmentValue(
                            acc,
                            assetTxsByAcc.GetValueOrDefault(acc.Id),
                            day);
                        if (!rawValue.HasValue)
                        {
                            pointPartial = true;
                            allPartialReasons.Add("missing_historical_valuation");
                            continue;
                        }
                    }
                    else
                    {
                        rawValue = ReplayStandardAccountBalanceOnDay(
                            acc,
                            walletTxsByAcc.GetValueOrDefault(acc.Id),
                            accountById,
                            day);
                        if (type == "certificate")
                        {
                            rawValue = Math.Max(0m, rawValue.Value);
                        }
                    }

                    var rate = await ResolveRateOnDayAsync(accCurr);
                    if (!rate.HasValue) continue;

                    var converted = Math.Round(rawValue.Value * rate.Value, 2, MidpointRounding.AwayFromZero);
                    if (type == "credit_card")
                    {
                        debt += converted;
                    }
                    else if (IsMetalAccount(type) || type is "investment" or "certificate" or "savings")
                    {
                        assets += converted;
                    }
                    else
                    {
                        liquid += converted;
                    }
                }

                // Independent SavingsGoals direct cash (never linked certificates/gold)
                foreach (var g in goals)
                {
                    if (day < goalStartDates[g.Id]) continue;

                    var goalCash = isToday
                        ? g.ContributedAmount
                        : ReplaySavingsGoalCashOnDay(g, goalTxsByGoal.GetValueOrDefault(g.Id), day);
                    if (goalCash <= 0m) continue;

                    var gCurr = string.IsNullOrWhiteSpace(g.Currency) ? baseCurrency : g.Currency.Trim().ToUpperInvariant();
                    var gRate = await ResolveRateOnDayAsync(gCurr);
                    if (gRate.HasValue)
                    {
                        assets += Math.Round(goalCash * gRate.Value, 2, MidpointRounding.AwayFromZero);
                    }
                }

                var source = isToday ? "current" : "ledger";

                // If historical reconstruction had a gap (e.g., missing historical FX/valuation)
                // and we have a real stored WealthSnapshot for that day with no subsequent mutation affecting <= day, use it.
                if (!isToday && pointPartial && snapshotsByDate.TryGetValue(day, out var snap) &&
                    string.Equals(snap.BaseCurrency, baseCurrency, StringComparison.OrdinalIgnoreCase) &&
                    !HasMutationAffectingDay(day, snap.UpdatedAt))
                {
                    liquid = snap.TotalLiquidBalance;
                    assets = snap.TotalAssetsValue;
                    debt = snap.TotalDebtsAndCredit;
                    pointPartial = string.Equals(snap.ConversionStatus, "partial", StringComparison.OrdinalIgnoreCase);
                    pointUnconverted.Clear();
                    if (!string.IsNullOrWhiteSpace(snap.UnconvertedCurrenciesJson))
                    {
                        try
                        {
                            var parsed = System.Text.Json.JsonSerializer.Deserialize<List<string>>(snap.UnconvertedCurrenciesJson);
                            if (parsed != null)
                            {
                                foreach (var c in parsed) pointUnconverted.Add(c);
                            }
                        }
                        catch { }
                    }
                    source = "snapshot";
                }

                foreach (var c in pointUnconverted) allUnconverted.Add(c);

                points.Add(new WealthHistoryPointDto
                {
                    Date = day,
                    NetWorth = (liquid + assets) - debt,
                    TotalLiquidBalance = liquid,
                    TotalAssetsValue = assets,
                    TotalDebtsAndCredit = debt,
                    IsPartial = pointPartial,
                    CoverageSource = source,
                    UnconvertedCurrencies = pointUnconverted.OrderBy(c => c).ToList()
                });
            }

            return new WealthHistoryDto
            {
                Range = normalizedRange,
                BaseCurrency = baseCurrency,
                FromDate = fromDate,
                ToDate = endDate,
                HasHistory = points.Count > 0,
                IsPartialHistory = points.Any(p => p.IsPartial),
                PartialReasonCodes = allPartialReasons.OrderBy(r => r).ToList(),
                UnconvertedCurrencies = allUnconverted.OrderBy(c => c).ToList(),
                Points = points
            };
        }

        private static DateTime MinDate(DateTime a, DateTime b) => a <= b ? a : b;

        private static List<DateTime> BuildEvaluationDates(DateTime fromDate, DateTime endDate, HashSet<DateTime> eventDates)
        {
            var totalDays = (int)(endDate - fromDate).TotalDays + 1;
            if (totalDays <= 366)
            {
                var list = new List<DateTime>(totalDays);
                for (var d = fromDate; d <= endDate; d = d.AddDays(1))
                {
                    list.Add(d);
                }
                return list;
            }

            var step = Math.Max(1, totalDays / 180);
            var set = new SortedSet<DateTime>(eventDates);
            for (var d = fromDate; d <= endDate; d = d.AddDays(step))
            {
                set.Add(d);
            }
            set.Add(fromDate);
            set.Add(endDate);
            return set.ToList();
        }

        private static decimal ReplayStandardAccountBalanceOnDay(
            Account acc,
            List<WalletTransaction>? txs,
            Dictionary<int, Account> accountById,
            DateTime day)
        {
            var balance = acc.Balance;
            if (txs == null || txs.Count == 0) return balance;

            var isCreditCard = string.Equals(acc.Type, "credit_card", StringComparison.OrdinalIgnoreCase);

            foreach (var tx in txs)
            {
                if (tx.TransactionDate.Date <= day) continue;

                var type = tx.Type?.Trim() ?? string.Empty;
                var isOutflow = type.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase) ||
                                type.Equals("Expense", StringComparison.OrdinalIgnoreCase);
                var isInflow = type.Equals("Deposit", StringComparison.OrdinalIgnoreCase) ||
                               type.Equals("Income", StringComparison.OrdinalIgnoreCase);
                var isTransfer = type.Equals("Transfer", StringComparison.OrdinalIgnoreCase);

                if (tx.AccountId == acc.Id)
                {
                    if (isOutflow || isTransfer)
                    {
                        var totalOut = tx.Amount + tx.TransferFee;
                        balance += isCreditCard ? -totalOut : totalOut;
                    }
                    else if (isInflow)
                    {
                        balance += isCreditCard ? tx.Amount : -tx.Amount;
                    }
                }
                else if (isTransfer && tx.ToAccountId == acc.Id)
                {
                    decimal destAmt;
                    if (tx.DestinationAmount.HasValue && tx.DestinationAmount.Value > 0m)
                    {
                        destAmt = tx.DestinationAmount.Value;
                    }
                    else
                    {
                        var sourceCurr = tx.AccountId.HasValue && accountById.TryGetValue(tx.AccountId.Value, out var src)
                            ? src.Currency
                            : tx.Currency;
                        if (string.Equals(sourceCurr, acc.Currency, StringComparison.OrdinalIgnoreCase) || tx.ExchangeRate <= 0m)
                        {
                            destAmt = tx.Amount;
                        }
                        else
                        {
                            destAmt = Math.Round(tx.Amount / tx.ExchangeRate, 2);
                        }
                    }

                    balance += isCreditCard ? destAmt : -destAmt;
                }
            }

            return balance;
        }

        private static decimal? ComputeHistoricalInvestmentValue(
            Account acc,
            List<AccountAssetTransaction>? txs,
            DateTime day)
        {
            if (txs == null || txs.Count == 0)
            {
                if (acc.HasExplicitPurchasePrice && acc.PurchasePrice.HasValue)
                {
                    return Math.Max(0m, acc.PurchasePrice.Value);
                }
                return acc.CreatedAt.Date <= day && acc.LastValuationDate?.Date <= day
                    ? Math.Max(0m, acc.Balance)
                    : null;
            }

            var valuations = txs.Where(t => t.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase)).ToList();
            var latestValBeforeOrOnDay = valuations.LastOrDefault(v => v.TransactionDate.Date <= day);
            if (latestValBeforeOrOnDay != null)
            {
                var valDate = latestValBeforeOrOnDay.TransactionDate.Date;
                var val = latestValBeforeOrOnDay.Amount;
                foreach (var tx in txs)
                {
                    if (tx.TransactionDate.Date <= valDate || tx.TransactionDate.Date > day) continue;
                    if (tx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase)) val += tx.Amount;
                    else if (tx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)) val -= tx.Amount;
                }
                return Math.Max(0m, val);
            }

            var firstValAfterDay = valuations.FirstOrDefault(v => v.TransactionDate.Date > day && v.OldValue.HasValue);
            if (firstValAfterDay != null)
            {
                var val = firstValAfterDay.OldValue!.Value;
                foreach (var tx in txs)
                {
                    if (tx.TransactionDate.Date <= day || tx.TransactionDate.Date > firstValAfterDay.TransactionDate.Date) continue;
                    if (tx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase)) val -= tx.Amount;
                    else if (tx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)) val += tx.Amount;
                }
                return Math.Max(0m, val);
            }

            // No Valuation rows exist at all — reconstruct from explicit purchase/capital transactions up to day
            var hasOnlyCapitalOrTrades = txs.Any(t =>
                t.TransactionDate.Date <= day &&
                t.Type is "AddCapital" or "WithdrawCapital" or "Buy" or "Sell" or "TopUp" or "Withdraw");
            if (hasOnlyCapitalOrTrades)
            {
                decimal running = acc.HasExplicitPurchasePrice && acc.PurchasePrice.HasValue ? acc.PurchasePrice.Value : 0m;
                foreach (var tx in txs)
                {
                    if (tx.TransactionDate.Date > day) continue;
                    decimal? txAmtInAccCurrency = null;
                    if (string.Equals(tx.Currency, acc.Currency, StringComparison.OrdinalIgnoreCase))
                    {
                        txAmtInAccCurrency = tx.Amount;
                    }
                    else if (tx.FinancialAccountAmount.HasValue &&
                             string.Equals(tx.FinancialAccountCurrency, acc.Currency, StringComparison.OrdinalIgnoreCase))
                    {
                        txAmtInAccCurrency = tx.FinancialAccountAmount.Value;
                    }
                    else if (tx.ExchangeRate > 0m && tx.ExchangeRate != 1.0m)
                    {
                        txAmtInAccCurrency = Math.Round(tx.Amount / tx.ExchangeRate, 2);
                    }

                    if (!txAmtInAccCurrency.HasValue)
                    {
                        return null;
                    }

                    if (tx.Type is "AddCapital" or "Buy" or "TopUp") running += txAmtInAccCurrency.Value;
                    else if (tx.Type is "WithdrawCapital" or "Sell" or "Withdraw") running -= txAmtInAccCurrency.Value;
                }
                return Math.Max(0m, running);
            }

            return null;
        }

        private static decimal? ComputeHistoricalMetalValue(
            Account acc,
            List<AccountMetalTransaction>? txs,
            Dictionary<DateTime, AccountMetalValuationSnapshot>? snapshotsByDay,
            Dictionary<(string MetalType, string Currency, DateTime Day), decimal> histPrices,
            string currency,
            DateTime day)
        {
            var weight = acc.MetalWeightGrams ?? 0m;
            if (txs != null)
            {
                foreach (var tx in txs)
                {
                    if (tx.TransactionDate.Date <= day) continue;
                    if (tx.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase)) weight -= tx.WeightGrams;
                    else if (tx.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase) ||
                             tx.Type.Equals("Disposal", StringComparison.OrdinalIgnoreCase)) weight += tx.WeightGrams;
                }
            }
            if (weight <= 0m) return 0m;

            if (acc.UseManualSellingPrice && acc.ManualSellingPricePerGram.HasValue && acc.ManualSellingPricePerGram.Value > 0m)
            {
                return Math.Round(weight * acc.ManualSellingPricePerGram.Value, 2, MidpointRounding.AwayFromZero);
            }

            if (snapshotsByDay != null && snapshotsByDay.TryGetValue(day, out var snap) && snap.Value > 0m)
            {
                return snap.Value;
            }

            var type = acc.Type.ToLowerInvariant();
            if (histPrices.TryGetValue((type, currency, day), out var perGram24) &&
                decimal.TryParse(acc.MetalKarat, System.Globalization.NumberStyles.Number, System.Globalization.CultureInfo.InvariantCulture, out var purity))
            {
                var divisor = type == "silver" ? 999m : 24m;
                if (purity > 0m && purity <= divisor)
                {
                    return Math.Round(perGram24 * (purity / divisor) * weight, 2, MidpointRounding.AwayFromZero);
                }
            }

            // If a metal Buy occurred on this exact day with an explicit price per gram, we know that day's valuation
            var buyOnDay = txs?.LastOrDefault(t => t.TransactionDate.Date == day && t.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase) && t.PricePerGram > 0m);
            if (buyOnDay != null)
            {
                return Math.Round(weight * buyOnDay.PricePerGram, 2, MidpointRounding.AwayFromZero);
            }

            return null;
        }

        private static decimal ReplayPortfolioCashOnDay(
            Account acc,
            List<PortfolioTransaction>? txs,
            DateTime day)
        {
            var cash = acc.Balance;
            if (txs == null || txs.Count == 0) return cash;
            foreach (var tx in txs)
            {
                if (tx.TransactionDate.Date <= day) continue;
                var affectsCash = tx.UsesPortfolioCash ||
                                  string.Equals(tx.SettlementMode, "opening_cash", StringComparison.OrdinalIgnoreCase) ||
                                  string.Equals(tx.SettlementMode, "portfolio_cash", StringComparison.OrdinalIgnoreCase);
                if (!affectsCash) continue;

                if (tx.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase)) cash -= tx.GrossAmount;
                else if (tx.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase)) cash += tx.GrossAmount;
                else if (tx.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase)) cash += (tx.GrossAmount + tx.FeeAmount);
                else if (tx.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase)) cash -= Math.Max(0m, tx.GrossAmount - tx.FeeAmount);
            }
            return cash;
        }

        private static decimal ComputePositionQuantityOnDay(
            PortfolioPosition pos,
            List<PortfolioTransaction>? txs,
            DateTime day)
        {
            var qty = pos.Quantity;
            if (txs == null) return qty;
            foreach (var tx in txs)
            {
                if (tx.PositionId != pos.Id || tx.TransactionDate.Date <= day || !tx.Quantity.HasValue) continue;
                if (tx.Type is "Buy" or "OpeningHolding") qty -= tx.Quantity.Value;
                else if (tx.Type == "Sell") qty += tx.Quantity.Value;
            }
            return qty;
        }

        private static bool HasPositionQuantityOnDay(
            PortfolioPosition pos,
            List<PortfolioTransaction>? txs,
            DateTime day)
        {
            if (pos.IsQuantityUnknown) return pos.CreatedAt.Date <= day;
            return ComputePositionQuantityOnDay(pos, txs, day) > 0m;
        }

        private static decimal? ComputeHistoricalPositionNativeValue(
            PortfolioPosition pos,
            List<PortfolioTransaction>? txs,
            Dictionary<(string Symbol, string Market, DateTime Day), (decimal Price, DateTime Ts)> marketPriceMap,
            DateTime day)
        {
            if (pos.IsQuantityUnknown)
            {
                var valTx = txs?
                    .Where(t => t.PositionId == pos.Id && t.TransactionDate.Date <= day &&
                                (t.Type == "Valuation" || t.Type == "OpeningHolding") && t.GrossAmount > 0m)
                    .OrderByDescending(t => t.TransactionDate)
                    .ThenByDescending(t => t.Id)
                    .FirstOrDefault();
                return valTx?.GrossAmount;
            }

            var qty = ComputePositionQuantityOnDay(pos, txs, day);
            if (qty <= 0m) return 0m;

            var key = (pos.Symbol.Trim().ToUpperInvariant(), pos.Market.Trim().ToUpperInvariant(), day);
            if (marketPriceMap.TryGetValue(key, out var marketPt) && marketPt.Price > 0m)
            {
                return Math.Round(qty * marketPt.Price, 2, MidpointRounding.AwayFromZero);
            }

            var dayPriceTx = txs?
                .Where(t => t.PositionId == pos.Id && t.TransactionDate.Date == day &&
                            t.UnitPrice.HasValue && t.UnitPrice.Value > 0m)
                .OrderByDescending(t => t.TransactionDate)
                .ThenByDescending(t => t.Id)
                .FirstOrDefault();
            if (dayPriceTx != null)
            {
                return Math.Round(qty * dayPriceTx.UnitPrice!.Value, 2, MidpointRounding.AwayFromZero);
            }

            return null;
        }

        private static decimal ReplaySavingsGoalCashOnDay(
            SavingsGoal goal,
            List<SavingsGoalTransaction>? txs,
            DateTime day)
        {
            var cash = goal.ContributedAmount;
            if (txs == null || txs.Count == 0) return cash;

            foreach (var tx in txs)
            {
                if (tx.Date.Date <= day) continue;
                var type = tx.Type?.Trim() ?? string.Empty;
                if (type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) ||
                    type.Equals("Contribution", StringComparison.OrdinalIgnoreCase))
                {
                    var delta = tx.FromNewContributedAmount > 0m ? tx.FromNewContributedAmount : tx.Amount;
                    cash -= delta;
                }
                else if (type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase) ||
                         type.Equals("Spend", StringComparison.OrdinalIgnoreCase))
                {
                    cash += tx.FromNewContributedAmount;
                }
            }

            return Math.Max(0m, cash);
        }

        public async Task<List<MetalValuationPointDto>?> GetMetalValuationHistoryAsync(int accountId, string userId, string range)
        {
            var account = await _accountRepo.GetAsync(a => a.Id == accountId && a.UserId == userId && !a.IsDeleted);
            if (account == null || !IsMetalAccount(account.Type)) return null;

            var now = DateTime.UtcNow;
            DateTime? start = range.ToUpperInvariant() switch
            {
                "1M" => now.AddMonths(-1),
                "3M" => now.AddMonths(-3),
                "1Y" => now.AddYears(-1),
                "ALL" => null,
                _ => throw new ArgumentException("Unsupported history range")
            };

            var snapshots = _metalSnapshotRepo == null ? new List<AccountMetalValuationSnapshot>() : await _metalSnapshotRepo.GetAllAsync(
                s => s.AccountId == accountId && s.UserId == userId &&
                     s.Currency == account.Currency && (!start.HasValue || s.RecordedAt >= start.Value),
                isTracking: false,
                orderBy: q => q.OrderBy(s => s.RecordedAt));

            var recorded = snapshots
                .GroupBy(s => s.RecordedAt.Date)
                .Select(day => day.OrderByDescending(s => s.RecordedAt).ThenByDescending(s => s.Id).First())
                .OrderBy(s => s.RecordedAt)
                .Select(s => new MetalValuationPointDto
                {
                    RecordedAt = s.RecordedAt,
                    Value = s.Value,
                    WeightGrams = s.WeightGrams,
                    Currency = s.Currency,
                    ValuationMethod = s.ValuationMethod
                })
                .ToList();

            if (_historicalMetalsService == null || _metalTxRepo == null) return recorded;
            var transactions = (await _metalTxRepo.GetAllAsync(
                t => t.AccountId == accountId && t.UserId == userId && !t.IsDeleted,
                orderBy: q => q.OrderBy(t => t.TransactionDate).ThenBy(t => t.Id)))
                .ToList();
            var firstBuy = transactions.Where(t => t.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase))
                .Select(t => (DateTime?)t.TransactionDate.Date).FirstOrDefault();
            if (!firstBuy.HasValue && transactions.Count > 0) return recorded;
            var ownedSince = firstBuy ?? account.MetalPurchaseDate?.Date ?? account.CreatedAt.Date;
            var from = start.HasValue && start.Value.Date > ownedSince ? start.Value.Date : ownedSince;
            var prices = await _historicalMetalsService.GetPricesAsync(account.Type, account.Currency, from);
            if (prices.Count == 0) return recorded;

            var holdings = new Dictionary<string, decimal>();
            var index = 0;
            var history = new List<MetalValuationPointDto>();
            foreach (var price in prices.OrderBy(p => p.Date))
            {
                while (index < transactions.Count && transactions[index].TransactionDate.Date <= price.Date)
                {
                    var movement = transactions[index++];
                    var delta = movement.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase)
                        ? movement.WeightGrams : -movement.WeightGrams;
                    holdings[movement.Karat] = Math.Max(0m,
                        holdings.GetValueOrDefault(movement.Karat) + delta);
                }
                if (transactions.Count == 0 && account.MetalWeightGrams > 0 && account.MetalKarat != null)
                    holdings[account.MetalKarat] = account.MetalWeightGrams.Value;
                if (holdings.Count == 0) continue;
                var value = 0m;
                var grams = 0m;
                foreach (var (karat, weight) in holdings)
                {
                    if (!decimal.TryParse(karat, System.Globalization.NumberStyles.Number,
                        System.Globalization.CultureInfo.InvariantCulture, out var purity)) continue;
                    var divisor = account.Type.Equals("silver", StringComparison.OrdinalIgnoreCase) ? 999m : 24m;
                    if (purity <= 0 || purity > divisor) continue;
                    grams += weight;
                    value += price.UsdPerOunce / 31.1034768m * purity / divisor * price.UsdToCurrency * weight;
                }
                history.Add(new MetalValuationPointDto
                {
                    RecordedAt = price.Date,
                    Value = Math.Round(value, 2),
                    WeightGrams = grams,
                    Currency = account.Currency,
                    ValuationMethod = "historical_market"
                });
            }
            if (recorded.Count > 0 && recorded[^1].RecordedAt.Date >= history.LastOrDefault()?.RecordedAt.Date)
                history.Add(recorded[^1]);
            return history.GroupBy(p => p.RecordedAt.Date)
                .Select(g => g.Last()).OrderBy(p => p.RecordedAt).ToList();
        }

        public Task<decimal?> GetHistoricalMetalPricePerGramAsync(string metalType, string karat,
            string currency, DateTime date) => _historicalMetalsService == null
                ? Task.FromResult<decimal?>(null)
                : _historicalMetalsService.GetPricePerGramOnDateAsync(metalType, karat, currency, date);

        private async Task RecordMetalValuationAsync(Account account, decimal value, decimal grams, string method)
        {
            if (_metalSnapshotRepo == null || account.Id <= 0) return;
            var latest = (await _metalSnapshotRepo.GetAllAsync(
                s => s.AccountId == account.Id && s.UserId == account.UserId,
                orderBy: q => q.OrderByDescending(s => s.RecordedAt).ThenByDescending(s => s.Id),
                take: 1)).FirstOrDefault();
            var today = DateTime.UtcNow.Date;
            if (latest != null && latest.RecordedAt.Date == today &&
                latest.Value == value && latest.WeightGrams == grams &&
                latest.Currency == account.Currency)
                return;

            await _metalSnapshotRepo.CreateAsync(new AccountMetalValuationSnapshot
            {
                AccountId = account.Id,
                UserId = account.UserId,
                RecordedAt = DateTime.UtcNow,
                Value = value,
                WeightGrams = grams,
                Currency = account.Currency,
                ValuationMethod = method
            });
        }

        public async Task<MetalAccountDetailsDto?> GetMetalAccountDetailsAsync(int accountId, string userId)
        {
            var account = await _accountRepo.GetAsync(
                filter: a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: true
            );

            if (account == null || !IsMetalAccount(account.Type)) return null;

            var allTxsForCard = _metalTxRepo != null
                ? await _metalTxRepo.GetAllAsync(
                    filter: t => t.AccountId == accountId && t.UserId == userId,
                    includeProperties: "FinancialAccount",
                    isTracking: false)
                : new List<AccountMetalTransaction>();

            bool hasAnyCreatedTransactions = allTxsForCard != null && allTxsForCard.Any();
            var txs = allTxsForCard?.Where(t => !t.IsDeleted)
                .OrderBy(t => t.TransactionDate).ThenBy(t => t.CreatedAt).ThenBy(t => t.Id)
                .ToList() ?? new List<AccountMetalTransaction>();

            var karatBreakdown = new List<KaratBreakdownDto>();
            var karats = txs.Select(t => t.Karat).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
            if (karats.Count == 0 && !string.IsNullOrWhiteSpace(account.MetalKarat))
            {
                karats.Add(account.MetalKarat);
            }
            if (karats.Count == 0)
            {
                karats.Add(account.Type == "gold" ? "21" : "925");
            }

            decimal totalRemainingGrams = 0m;
            decimal totalCurrentMarketValue = 0m;
            decimal totalCostBasis = 0m;

            var quotes = _metalsService != null
                ? await _metalsService.GetLiveMetalQuotesAsync(account.Currency)
                : new MetalPriceQuotesDto { UpdatedAt = DateTime.UtcNow, IsLive = false, Source = "offline" };

            var isMetalLive = quotes.GetIsMetalLive(account.Type);
            var metalSource = quotes.GetMetalSource(account.Type);
            var metalUpdatedAt = quotes.GetMetalUpdatedAt(account.Type);

            bool anyMarketPriceAvailable = false;
            bool anyKaratCostBasisOnly = false;

            var txCalculations = new Dictionary<int, (decimal CostBasis, decimal? RealizedPnL)>();

            foreach (var karat in karats)
            {
                var inv = ComputeKaratInventory(karat, txs, account.Currency);
                foreach (var kvp in inv.TransactionCalculations)
                {
                    txCalculations[kvp.Key] = kvp.Value;
                }

                totalRemainingGrams += inv.RemainingGrams;
                totalCostBasis += inv.RemainingCostBasis;

                if (inv.RemainingGrams <= 0)
                {
                    continue;
                }

                decimal currentPricePerGram = 0m;
                if (_metalsService != null)
                {
                    currentPricePerGram = await _metalsService.GetMetalPricePerGramAsync(account.Type, karat, account.Currency);
                }

                decimal? currentVal = null;
                decimal? pnl = null;
                decimal? pnlPct = null;
                string valuationMethod;

                if (currentPricePerGram > 0)
                {
                    anyMarketPriceAvailable = true;
                    valuationMethod = isMetalLive ? "live" : "cached";
                    currentVal = Math.Round(inv.RemainingGrams * currentPricePerGram, 2);
                    pnl = currentVal.Value - inv.RemainingCostBasis;
                    pnlPct = inv.RemainingCostBasis > 0 ? Math.Round((pnl.Value / inv.RemainingCostBasis) * 100m, 2) : 0m;
                    totalCurrentMarketValue += currentVal.Value;
                }
                else if (inv.RemainingCostBasis > 0)
                {
                    anyKaratCostBasisOnly = true;
                    valuationMethod = "cost_basis";
                    currentPricePerGram = inv.CurrentAvgCostPerGram;
                    currentVal = Math.Round(inv.RemainingCostBasis, 2);
                    pnl = null;
                    pnlPct = null;
                    totalCurrentMarketValue += currentVal.Value;
                }
                else
                {
                    valuationMethod = "unavailable";
                    currentVal = null;
                    pnl = null;
                    pnlPct = null;
                }

                karatBreakdown.Add(new KaratBreakdownDto
                {
                    Karat = karat,
                    WeightGrams = inv.RemainingGrams,
                    CurrentPricePerGram = currentPricePerGram > 0 ? currentPricePerGram : (decimal?)null,
                    CurrentValue = currentVal,
                    TotalCostBasis = inv.RemainingCostBasis,
                    AvgCostPerGram = inv.CurrentAvgCostPerGram,
                    UnrealizedGainLoss = pnl,
                    UnrealizedGainLossPercentage = pnlPct,
                    ValuationMethod = valuationMethod
                });
            }

            // Fallback to legacy fields ONLY if no transactions were EVER created for this card
            if (!hasAnyCreatedTransactions && account.MetalWeightGrams.HasValue && account.MetalWeightGrams.Value > 0)
            {
                totalRemainingGrams = account.MetalWeightGrams.Value;
                var karat = account.MetalKarat ?? (account.Type == "gold" ? "21" : "925");
                decimal currentPricePerGram = _metalsService != null
                    ? await _metalsService.GetMetalPricePerGramAsync(account.Type, karat, account.Currency)
                    : 0m;
                totalCostBasis = Math.Round(totalRemainingGrams * (account.MetalPurchasePricePerGram ?? 0m), 2);

                if (currentPricePerGram > 0)
                {
                    anyMarketPriceAvailable = true;
                    var val = Math.Round(totalRemainingGrams * currentPricePerGram, 2);
                    var pnl = val - totalCostBasis;
                    var pnlPct = totalCostBasis > 0 ? Math.Round((pnl / totalCostBasis) * 100m, 2) : 0m;
                    totalCurrentMarketValue = val;
                    karatBreakdown.Add(new KaratBreakdownDto
                    {
                        Karat = karat,
                        WeightGrams = totalRemainingGrams,
                        CurrentPricePerGram = currentPricePerGram,
                        CurrentValue = val,
                        TotalCostBasis = totalCostBasis,
                        AvgCostPerGram = account.MetalPurchasePricePerGram ?? 0m,
                        UnrealizedGainLoss = pnl,
                        UnrealizedGainLossPercentage = pnlPct,
                        ValuationMethod = isMetalLive ? "live" : "cached"
                    });
                }
                else if (totalCostBasis > 0)
                {
                    anyKaratCostBasisOnly = true;
                    totalCurrentMarketValue = totalCostBasis;
                    karatBreakdown.Add(new KaratBreakdownDto
                    {
                        Karat = karat,
                        WeightGrams = totalRemainingGrams,
                        CurrentPricePerGram = account.MetalPurchasePricePerGram,
                        CurrentValue = totalCostBasis,
                        TotalCostBasis = totalCostBasis,
                        AvgCostPerGram = account.MetalPurchasePricePerGram ?? 0m,
                        UnrealizedGainLoss = null,
                        UnrealizedGainLossPercentage = null,
                        ValuationMethod = "cost_basis"
                    });
                }
            }

            decimal effectiveEstimatedValue;
            if (totalRemainingGrams <= 0m)
            {
                effectiveEstimatedValue = 0m;
                account.Balance = 0m;
                account.MetalWeightGrams = 0m;
            }
            else
            {
                effectiveEstimatedValue = Math.Round(totalCurrentMarketValue, 2);
                account.Balance = effectiveEstimatedValue;
                account.MetalWeightGrams = totalRemainingGrams;
            }

            string overallValuationMethod;
            if (totalRemainingGrams <= 0m)
            {
                overallValuationMethod = "zero";
            }
            else if (anyKaratCostBasisOnly && anyMarketPriceAvailable)
            {
                overallValuationMethod = "mixed";
            }
            else if (anyKaratCostBasisOnly && !anyMarketPriceAvailable)
            {
                overallValuationMethod = "cost_basis";
            }
            else if (anyMarketPriceAvailable)
            {
                overallValuationMethod = isMetalLive ? "live" : "cached";
            }
            else
            {
                overallValuationMethod = "unavailable";
            }

            decimal? totalPnL = null;
            decimal? totalPnLPct = null;
            if (anyMarketPriceAvailable && effectiveEstimatedValue > 0)
            {
                totalPnL = effectiveEstimatedValue - totalCostBasis;
                totalPnLPct = totalCostBasis > 0 ? Math.Round((totalPnL.Value / totalCostBasis) * 100m, 2) : 0m;
            }

            decimal? manualEstVal = null;
            if (account.UseManualSellingPrice && account.ManualSellingPricePerGram.HasValue && account.ManualSellingPricePerGram.Value > 0 && totalRemainingGrams > 0)
            {
                manualEstVal = Math.Round(totalRemainingGrams * account.ManualSellingPricePerGram.Value, 2);
            }

            await RecordMetalValuationAsync(account, effectiveEstimatedValue, totalRemainingGrams, overallValuationMethod);
            await _accountRepo.UpdateAsync(account);
            await _accountRepo.SaveAsync();

            // Map transactions sorted newest first
            var sortedTxsForDisplay = txs.OrderByDescending(t => t.TransactionDate).ThenByDescending(t => t.CreatedAt).ToList();
            var transactionDtos = sortedTxsForDisplay.Select(t =>
            {
                txCalculations.TryGetValue(t.Id, out var calc);
                return new MetalTransactionDto
                {
                    Id = t.Id,
                    AccountId = t.AccountId,
                    Type = t.Type,
                    Karat = t.Karat,
                    WeightGrams = t.WeightGrams,
                    PricePerGram = t.PricePerGram,
                    TotalAmount = t.TotalAmount,
                    Currency = t.Currency,
                    ExchangeRateToAccountCurrency = t.ExchangeRateToAccountCurrency,
                    FinancialAccountId = t.FinancialAccountId,
                    FinancialAccountName = t.FinancialAccount?.Name,
                    LinkedWalletTransactionId = t.LinkedWalletTransactionId,
                    TransactionDate = t.TransactionDate,
                    Notes = t.Notes,
                    CreatedAt = t.CreatedAt,
                    CostBasisForSoldPortion = calc.CostBasis > 0 ? calc.CostBasis : null,
                    RealizedGainLoss = calc.RealizedPnL
                };
            }).ToList();

            return new MetalAccountDetailsDto
            {
                AccountId = account.Id,
                AccountName = account.Name,
                IconCode = account.IconCode,
                Currency = account.Currency,
                MetalType = account.Type,
                TotalWeightGrams = totalRemainingGrams,
                CurrentEstimatedValue = effectiveEstimatedValue,
                TotalCostBasis = totalCostBasis,
                UnrealizedGainLoss = totalPnL,
                UnrealizedGainLossPercentage = totalPnLPct,
                PriceUpdatedAt = metalUpdatedAt,
                IsPriceLive = isMetalLive,
                PriceSource = metalSource,
                OverallValuationMethod = overallValuationMethod,
                UseManualSellingPrice = account.UseManualSellingPrice,
                ManualSellingPricePerGram = account.ManualSellingPricePerGram,
                ManualEstimatedValue = manualEstVal,
                ExcludeFromTotal = account.ExcludeFromTotal,
                KaratBreakdown = karatBreakdown,
                Transactions = transactionDtos
            };
        }

        public async Task<MetalTransactionDto> AddMetalTransactionAsync(int accountId, string userId, CreateMetalTransactionDto dto)
        {
            var dbTx = await _accountRepo.BeginTransactionAsync();
            Account? financialAccount = null;
            decimal? originalFinBalance = null;
            try
            {
                var account = await _accountRepo.GetAsync(
                    filter: a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                    isTracking: true
                );

                if (account == null || !IsMetalAccount(account.Type))
                    throw new InvalidOperationException("Metal account not found.");

                if (dto.WeightGrams <= 0)
                    throw new ArgumentException("Weight in grams must be greater than zero.");

                var normType = dto.Type.Trim();
                if (!normType.Equals("Buy", StringComparison.OrdinalIgnoreCase) &&
                    !normType.Equals("Sell", StringComparison.OrdinalIgnoreCase) &&
                    !normType.Equals("Disposal", StringComparison.OrdinalIgnoreCase))
                {
                    normType = "Buy";
                }

                var karat = string.IsNullOrWhiteSpace(dto.Karat)
                    ? (account.Type == "gold" ? "21" : "925")
                    : dto.Karat.Trim();

                var existingTxs = _metalTxRepo != null
                    ? await _metalTxRepo.GetAllAsync(t => t.AccountId == accountId && !t.IsDeleted, isTracking: false)
                    : new List<AccountMetalTransaction>();

                // Validate available quantity for sell/disposal using inventory calculation
                if (normType.Equals("Sell", StringComparison.OrdinalIgnoreCase) ||
                    normType.Equals("Disposal", StringComparison.OrdinalIgnoreCase))
                {
                    var inv = ComputeKaratInventory(karat, existingTxs, account.Currency);
                    var availableGrams = inv.RemainingGrams;

                    if (dto.WeightGrams > availableGrams)
                    {
                        throw new InvalidOperationException($"الكمية المتاحة لعيار {karat} هي {availableGrams:G29} جم فقط. لا يمكن بيع أو إخراج {dto.WeightGrams:G29} جم.");
                    }
                }

                // Calculate price per gram and total amount in transaction currency
                decimal pricePerGram = dto.PricePerGram;
                decimal totalAmount = dto.TotalAmount;

                if (normType.Equals("Disposal", StringComparison.OrdinalIgnoreCase))
                {
                    pricePerGram = 0m;
                    totalAmount = 0m;
                }
                else
                {
                    if (totalAmount > 0 && pricePerGram <= 0)
                    {
                        pricePerGram = Math.Round(totalAmount / dto.WeightGrams, 2);
                    }
                    else if (pricePerGram > 0 && totalAmount <= 0)
                    {
                        totalAmount = Math.Round(pricePerGram * dto.WeightGrams, 2);
                    }
                }

                var txCurrency = string.IsNullOrWhiteSpace(dto.Currency) ? account.Currency : dto.Currency.Trim().ToUpperInvariant();
                var accountCurrency = account.Currency.Trim().ToUpperInvariant();

                // Compute and validate exchange rate to metal account currency
                decimal rateToAccountCurrency = 1.0m;
                if (!string.Equals(txCurrency, accountCurrency, StringComparison.OrdinalIgnoreCase))
                {
                    if (dto.ExchangeRateToAccountCurrency.HasValue && dto.ExchangeRateToAccountCurrency.Value > 0)
                    {
                        rateToAccountCurrency = dto.ExchangeRateToAccountCurrency.Value;
                    }
                    else if (_metalsService != null)
                    {
                        var fetchedRate = await _metalsService.GetExchangeRateAsync(txCurrency, accountCurrency);
                        if (fetchedRate.HasValue && fetchedRate.Value > 0)
                        {
                            rateToAccountCurrency = fetchedRate.Value;
                        }
                        else
                        {
                            throw new InvalidOperationException($"تعذر الحصول على سعر تحويل من {txCurrency} إلى {accountCurrency}. يرجى تحديد سعر التحويل يدويًا.");
                        }
                    }
                    else
                    {
                        throw new InvalidOperationException($"يرجى تحديد سعر التحويل من {txCurrency} إلى {accountCurrency}.");
                    }
                }

                // Financial Account Integration (Asset purchase / Asset disposal)
                int? linkedWalletTxId = null;

                if (dto.FinancialAccountId.HasValue)
                {
                    financialAccount = await _accountRepo.GetAsync(
                        a => a.Id == dto.FinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                        isTracking: true
                    );
                    if (financialAccount != null)
                    {
                        originalFinBalance = financialAccount.Balance;
                    }

                    if (financialAccount == null)
                        throw new InvalidOperationException("Financial account not found.");

                    if (_walletTxRepo != null && totalAmount > 0)
                    {
                        var finCurrency = financialAccount.Currency.Trim().ToUpperInvariant();
                        decimal finAmount = totalAmount;
                        decimal rateToFinCurrency = 1.0m;

                        if (!string.Equals(txCurrency, finCurrency, StringComparison.OrdinalIgnoreCase))
                        {
                            if (_metalsService != null)
                            {
                                var fetchedFinRate = await _metalsService.GetExchangeRateAsync(txCurrency, finCurrency);
                                if (fetchedFinRate.HasValue && fetchedFinRate.Value > 0)
                                {
                                    rateToFinCurrency = fetchedFinRate.Value;
                                    finAmount = Math.Round(totalAmount * rateToFinCurrency, 2);
                                }
                                else
                                {
                                    throw new InvalidOperationException($"تعذر الحصول على سعر تحويل من {txCurrency} إلى عملة الحساب المالي {finCurrency}.");
                                }
                            }
                        }

                        if (normType.Equals("Buy", StringComparison.OrdinalIgnoreCase))
                        {
                            financialAccount.Balance -= finAmount;
                            await _accountRepo.UpdateAsync(financialAccount);

                            var rateDesc = rateToFinCurrency != 1.0m ? $" (سعر التحويل: {rateToFinCurrency:G29} {finCurrency}/{txCurrency})" : "";
                            var walletTx = new WalletTransaction
                            {
                                UserId = userId,
                                AccountId = financialAccount.Id,
                                Amount = finAmount,
                                Currency = financialAccount.Currency,
                                Type = "Withdrawal",
                                Title = $"شراء {account.Name} ({dto.WeightGrams:G29} جم عيار {karat})",
                                Description = $"شراء أصل - {totalAmount:N2} {txCurrency}{rateDesc} (لا يُحسب كمصروف استهلاكي)",
                                Tags = "asset_purchase,precious_metal",
                                TransactionDate = dto.TransactionDate ?? DateTime.UtcNow,
                                CreatedAt = DateTime.UtcNow
                            };
                            await _walletTxRepo.CreateAsync(walletTx);
                            await _walletTxRepo.SaveAsync();
                            linkedWalletTxId = walletTx.Id;
                        }
                        else if (normType.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                        {
                            financialAccount.Balance += finAmount;
                            await _accountRepo.UpdateAsync(financialAccount);

                            var rateDesc = rateToFinCurrency != 1.0m ? $" (سعر التحويل: {rateToFinCurrency:G29} {finCurrency}/{txCurrency})" : "";
                            var walletTx = new WalletTransaction
                            {
                                UserId = userId,
                                AccountId = financialAccount.Id,
                                Amount = finAmount,
                                Currency = financialAccount.Currency,
                                Type = "Deposit",
                                Title = $"بيع {account.Name} ({dto.WeightGrams:G29} جم عيار {karat})",
                                Description = $"حصيلة بيع أصل - {totalAmount:N2} {txCurrency}{rateDesc} (لا تُحسب كدخل اعتيادي)",
                                Tags = "asset_sale,precious_metal",
                                TransactionDate = dto.TransactionDate ?? DateTime.UtcNow,
                                CreatedAt = DateTime.UtcNow
                            };
                            await _walletTxRepo.CreateAsync(walletTx);
                            await _walletTxRepo.SaveAsync();
                            linkedWalletTxId = walletTx.Id;
                        }
                    }
                }

                var metalTx = new AccountMetalTransaction
                {
                    AccountId = accountId,
                    UserId = userId,
                    Type = normType,
                    Karat = karat,
                    WeightGrams = dto.WeightGrams,
                    PricePerGram = pricePerGram,
                    TotalAmount = totalAmount,
                    Currency = txCurrency,
                    ExchangeRateToAccountCurrency = rateToAccountCurrency,
                    FinancialAccountId = dto.FinancialAccountId,
                    LinkedWalletTransactionId = linkedWalletTxId,
                    TransactionDate = dto.TransactionDate ?? DateTime.UtcNow,
                    Notes = dto.Notes,
                    CreatedAt = DateTime.UtcNow
                };

                if (_metalTxRepo != null)
                {
                    await _metalTxRepo.CreateAsync(metalTx);
                    await _metalTxRepo.SaveAsync();
                }

                await RefreshMetalAccountValuationAsync(account);
                await _accountRepo.UpdateAsync(account);
                await _accountRepo.SaveAsync();

                if (dbTx != null)
                {
                    await _accountRepo.CommitTransactionAsync();
                    await dbTx.DisposeAsync();
                }

                return new MetalTransactionDto
                {
                    Id = metalTx.Id,
                    AccountId = metalTx.AccountId,
                    Type = metalTx.Type,
                    Karat = metalTx.Karat,
                    WeightGrams = metalTx.WeightGrams,
                    PricePerGram = metalTx.PricePerGram,
                    TotalAmount = metalTx.TotalAmount,
                    Currency = metalTx.Currency,
                    ExchangeRateToAccountCurrency = metalTx.ExchangeRateToAccountCurrency,
                    FinancialAccountId = metalTx.FinancialAccountId,
                    FinancialAccountName = financialAccount?.Name,
                    LinkedWalletTransactionId = metalTx.LinkedWalletTransactionId,
                    TransactionDate = metalTx.TransactionDate,
                    Notes = metalTx.Notes,
                    CreatedAt = metalTx.CreatedAt
                };
            }
            catch
            {
                if (financialAccount != null && originalFinBalance.HasValue)
                {
                    financialAccount.Balance = originalFinBalance.Value;
                }
                if (dbTx != null)
                {
                    await _accountRepo.RollbackTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                throw;
            }
        }

        public async Task<bool> DeleteMetalTransactionAsync(int accountId, int transactionId, string userId)
        {
            if (_metalTxRepo == null) return false;

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var metalTx = await _metalTxRepo.GetAsync(
                    t => t.Id == transactionId && t.AccountId == accountId && t.UserId == userId && !t.IsDeleted,
                    isTracking: true
                );

                if (metalTx == null) return false;

                var account = await _accountRepo.GetAsync(
                    a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                    isTracking: true
                );

                if (account == null) return false;

                // Reverse financial transaction if linked
                if (metalTx.FinancialAccountId.HasValue)
                {
                    var finAcc = await _accountRepo.GetAsync(
                        a => a.Id == metalTx.FinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                        isTracking: true
                    );

                    if (metalTx.LinkedWalletTransactionId.HasValue && _walletTxRepo != null)
                    {
                        var wTx = await _walletTxRepo.GetAsync(t => t.Id == metalTx.LinkedWalletTransactionId.Value && !t.IsDeleted, isTracking: true);
                        if (wTx != null)
                        {
                            var recordedAmount = wTx.Amount;
                            if (finAcc != null)
                            {
                                if (metalTx.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase))
                                {
                                    finAcc.Balance += recordedAmount; // Return spent money
                                }
                                else if (metalTx.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                                {
                                    finAcc.Balance -= recordedAmount; // Revert received money
                                }
                                await _accountRepo.UpdateAsync(finAcc);
                            }

                            wTx.IsDeleted = true;
                            wTx.UpdatedAt = DateTime.UtcNow;
                            await _walletTxRepo.UpdateAsync(wTx);
                            await _walletTxRepo.SaveAsync();
                        }
                    }
                    else if (finAcc != null && metalTx.TotalAmount > 0)
                    {
                        if (metalTx.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase))
                        {
                            finAcc.Balance += metalTx.TotalAmount;
                        }
                        else if (metalTx.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                        {
                            finAcc.Balance -= metalTx.TotalAmount;
                        }
                        await _accountRepo.UpdateAsync(finAcc);
                    }
                }

                metalTx.IsDeleted = true;
                metalTx.UpdatedAt = DateTime.UtcNow;
                await _metalTxRepo.UpdateAsync(metalTx);
                await _metalTxRepo.SaveAsync();

                await RefreshMetalAccountValuationAsync(account);
                await _accountRepo.UpdateAsync(account);
                await _accountRepo.SaveAsync();

                if (dbTx != null)
                {
                    await _accountRepo.CommitTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                return true;
            }
            catch
            {
                if (dbTx != null)
                {
                    await _accountRepo.RollbackTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                throw;
            }
        }

        public async Task<AccountDto?> UpdateMetalSettingsAsync(int accountId, string userId, UpdateMetalSettingsDto dto)
        {
            var account = await _accountRepo.GetAsync(
                filter: a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: true
            );

            if (account == null || !IsMetalAccount(account.Type)) return null;

            if (!string.IsNullOrWhiteSpace(dto.Name))
                account.Name = dto.Name.Trim();

            if (dto.IconCode.HasValue)
                account.IconCode = dto.IconCode.Value;

            if (!string.IsNullOrWhiteSpace(dto.Currency))
                account.Currency = dto.Currency.ToUpperInvariant();

            if (dto.ExcludeFromTotal.HasValue)
                account.ExcludeFromTotal = dto.ExcludeFromTotal.Value;

            if (dto.UseManualSellingPrice.HasValue)
                account.UseManualSellingPrice = dto.UseManualSellingPrice.Value;

            if (dto.ManualSellingPricePerGram.HasValue)
                account.ManualSellingPricePerGram = dto.ManualSellingPricePerGram.Value;

            account.UpdatedAt = DateTime.UtcNow;

            await RefreshMetalAccountValuationAsync(account);
            await _accountRepo.UpdateAsync(account);
            await _accountRepo.SaveAsync();

            var resultDto = MapToDto(account);
            if (string.Equals(account.Type, "portfolio", StringComparison.OrdinalIgnoreCase) && _portfolioPositionRepo != null)
            {
                var posList = await _portfolioPositionRepo.GetAllAsync(
                    p => p.UserId == userId && p.PortfolioAccountId == account.Id && !p.IsDeleted && (p.Quantity > 0 || (p.IsQuantityUnknown && p.ManualMarketValue > 0)));
                await EnrichPortfolioAccountDtoAsync(resultDto, account, posList);
            }
            return resultDto;
        }

        public async Task<MetalPriceQuotesDto> GetLiveMetalQuotesAsync(string currency)
        {
            if (_metalsService == null)
            {
                return new MetalPriceQuotesDto
                {
                    Currency = currency,
                    UpdatedAt = DateTime.UtcNow,
                    IsLive = false,
                    Source = "offline"
                };
            }
            return await _metalsService.GetLiveMetalQuotesAsync(currency);
        }

        public async Task<decimal?> GetExchangeRateAsync(string fromCurrency, string toCurrency)
        {
            if (string.IsNullOrWhiteSpace(fromCurrency) || string.IsNullOrWhiteSpace(toCurrency))
                return null;
            var from = fromCurrency.Trim().ToUpperInvariant();
            var to = toCurrency.Trim().ToUpperInvariant();
            if (from == to)
                return 1.0m;

            if (_metalsService != null)
            {
                var liveRate = await _metalsService.GetExchangeRateAsync(from, to);
                if (liveRate.HasValue && liveRate.Value > 0)
                    return liveRate;
            }

            if (_currencyRepo == null)
                return null;

            var currencies = await _currencyRepo.GetAllAsync(c => c.Code == from || c.Code == to);
            var fromRateToEgp = from == "EGP" ? 1.0m : currencies
                .FirstOrDefault(c => string.Equals(c.Code, from, StringComparison.OrdinalIgnoreCase))?.ExchangeRateToEgp;
            var toRateToEgp = to == "EGP" ? 1.0m : currencies
                .FirstOrDefault(c => string.Equals(c.Code, to, StringComparison.OrdinalIgnoreCase))?.ExchangeRateToEgp;
            if (fromRateToEgp > 0 && toRateToEgp > 0)
                return fromRateToEgp.Value / toRateToEgp.Value;
            return null;
        }

        public async Task<AssetAccountDetailsDto?> GetAssetAccountDetailsAsync(int accountId, string userId)
        {
            var account = await _accountRepo.GetAsync(
                filter: a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                includeProperties: "Institution",
                isTracking: false
            );

            if (account == null || !IsAssetAccount(account)) return null;

            var assetTxs = _assetTxRepo != null
                ? await _assetTxRepo.GetAllAsync(
                    filter: t => t.AccountId == accountId && t.UserId == userId && !t.IsDeleted,
                    includeProperties: "FinancialAccount",
                    orderBy: q => q.OrderByDescending(t => t.TransactionDate).ThenByDescending(t => t.Id),
                    isTracking: false
                )
                : new List<AccountAssetTransaction>();

            var revenues = assetTxs.Where(t => t.Type.Equals("Income", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
            var expenses = assetTxs.Where(t => t.Type.Equals("Expense", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
            var netOperating = revenues - expenses;

            decimal totalInvested;
            bool hasReliableCostBasis;
            bool hasExplicitBase = account.HasExplicitPurchasePrice && account.PurchasePrice.HasValue && account.PurchasePrice.Value > 0;
            decimal? explicitPurchasePrice = hasExplicitBase ? account.PurchasePrice!.Value : null;

            if (account.PropertyCategory == "fund")
            {
                var topUps = assetTxs.Where(t => t.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) && !t.IsInitialFunding).Sum(t => t.Amount);
                var withdrawals = assetTxs.Where(t => t.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
                var baseCap = explicitPurchasePrice ?? 0m;
                totalInvested = baseCap + topUps - withdrawals;
                hasReliableCostBasis = hasExplicitBase || (topUps > 0 && account.InitialBalance == 0m && !account.PurchasePrice.HasValue);
            }
            else if (IsPhysicalOrBusinessAssetCategory(account.PropertyCategory))
            {
                var addCap = assetTxs.Where(t => t.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && !t.IsInitialFunding).Sum(t => t.Amount);
                var withCap = assetTxs.Where(t => t.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
                var baseCap = explicitPurchasePrice ?? 0m;
                totalInvested = Math.Max(0m, baseCap + addCap - withCap);
                hasReliableCostBasis = hasExplicitBase || (addCap > 0 && account.InitialBalance == 0m && !account.PurchasePrice.HasValue);
            }
            else
            {
                totalInvested = explicitPurchasePrice ?? 0m;
                hasReliableCostBasis = hasExplicitBase;
            }

            var costBasis = hasReliableCostBasis ? totalInvested : 0m;
            var valueDiff = hasReliableCostBasis ? (account.Balance - costBasis) : 0m;

            var saleTx = assetTxs.FirstOrDefault(t => t.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase));
            var soldPrice = account.SoldPrice ?? saleTx?.Amount;
            var soldDate = account.SoldDate ?? saleTx?.TransactionDate;
            decimal? realizedProfitLoss = (soldPrice.HasValue && hasReliableCostBasis)
                ? soldPrice.Value - costBasis
                : (decimal?)null;

            var lastValuationDate = account.LastValuationDate ??
                assetTxs.FirstOrDefault(t => t.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase))?.TransactionDate;

            var valueHistory = BuildAssetValueHistory(account, assetTxs);
            decimal? estimatedValue = null;
            if (account.AutoEstimateValue && account.EstimateRateYearly is > 0m and <= 100m &&
                account.EstimateDirection is "up" or "down" && account.Status == "active")
            {
                var anchor = lastValuationDate ?? account.CreatedAt;
                var days = Math.Max(0, (DateTime.UtcNow - anchor).TotalDays);
                var signedRate = (double)(account.EstimateRateYearly.Value / 100m) *
                    (account.EstimateDirection == "down" ? -1d : 1d);
                var projected = (double)account.Balance * Math.Pow(1d + signedRate, days / 365d);
                if (double.IsFinite(projected) && projected >= 0d && projected <= (double)decimal.MaxValue)
                    estimatedValue = Math.Round((decimal)projected, 2);
            }

            return new AssetAccountDetailsDto
            {
                Account = MapToDto(account),
                CurrentValue = account.Balance,
                EstimatedValue = estimatedValue,
                LastValuationDate = lastValuationDate,
                PurchasePrice = explicitPurchasePrice,
                PurchaseDate = account.PurchaseDate ?? account.CreatedAt,
                TotalInvestedCapital = totalInvested,
                TotalRevenues = revenues,
                TotalExpenses = expenses,
                NetOperatingProfit = netOperating,
                ValueDifference = valueDiff,
                HasReliableCostBasis = hasReliableCostBasis,
                RealizedProfitLoss = realizedProfitLoss,
                SoldPrice = soldPrice,
                SoldDate = soldDate,
                SaleProceedsAmount = saleTx != null ? (saleTx.FinancialAccountAmount ?? saleTx.Amount) : null,
                SaleProceedsCurrency = saleTx != null ? (saleTx.FinancialAccountCurrency ?? saleTx.FinancialAccount?.Currency ?? saleTx.Currency) : null,
                SaleExchangeRate = saleTx?.ExchangeRate,
                SaleFinancialAccountName = saleTx?.FinancialAccount?.Name,
                ValueHistory = valueHistory,
                Transactions = assetTxs.Select(t => new AssetTransactionDto
                {
                    Id = t.Id,
                    AccountId = t.AccountId,
                    Type = t.Type,
                    Amount = t.Amount,
                    OldValue = t.OldValue,
                    ExchangeRate = t.ExchangeRate,
                    FinancialAccountAmount = t.FinancialAccountAmount,
                    Currency = t.Currency,
                    FinancialAccountCurrency = t.FinancialAccountCurrency ?? t.FinancialAccount?.Currency,
                    TransactionDate = t.TransactionDate,
                    Title = t.Title,
                    Notes = t.Notes,
                    FinancialAccountId = t.FinancialAccountId,
                    FinancialAccountName = t.FinancialAccount?.Name,
                    LinkedWalletTransactionId = t.LinkedWalletTransactionId,
                    LinkedAssetTransactionId = t.LinkedAssetTransactionId,
                    IsInitialFunding = t.IsInitialFunding,
                    CreatedAt = t.CreatedAt
                }).ToList()
            };
        }

        private async Task<int?> ValidateDefaultPaymentAccountAsync(
            string userId,
            string? accountType,
            int? defaultPaymentAccountId,
            int? selfAccountId = null)
        {
            if (!defaultPaymentAccountId.HasValue)
                return null;

            if (!string.Equals(accountType?.Trim(), "credit_card", StringComparison.OrdinalIgnoreCase))
                return null;

            if (selfAccountId.HasValue && defaultPaymentAccountId.Value == selfAccountId.Value)
                throw new ArgumentException("A credit card cannot be its own default payment account.");

            var paymentAccount = await _accountRepo.GetAsync(
                a => a.Id == defaultPaymentAccountId.Value && a.UserId == userId && !a.IsDeleted,
                isTracking: false);

            if (paymentAccount == null)
                throw new ArgumentException("Default payment account was not found.");

            if (!CreditCardService.IsLiquidPaymentAccount(paymentAccount))
                throw new ArgumentException("Default payment account must be an active liquid financial account (cash, bank, or e-wallet).");

            return paymentAccount.Id;
        }

        private static void ValidateCreditCardInputs(string? type, decimal balance, decimal? creditLimit)
        {
            if (!string.Equals(type?.Trim(), "credit_card", StringComparison.OrdinalIgnoreCase))
                return;

            if (creditLimit.HasValue && creditLimit.Value < 0m)
                throw new ArgumentException("Credit limit cannot be negative.");

            if (balance < 0m)
                throw new ArgumentException("Available credit cannot exceed credit limit.");

            if (creditLimit.HasValue && balance > creditLimit.Value)
                throw new ArgumentException("Credit card debt cannot exceed credit limit.");
        }

        private static void ValidateValuationPreferences(CreateAccountDto dto)
        {
            if (dto.EstimateRateYearly.HasValue &&
                (dto.EstimateRateYearly.Value < 0m || dto.EstimateRateYearly.Value > 100m))
                throw new ArgumentException("Yearly estimate must be between 0 and 100 percent.");
            if (dto.EstimateDirection != null && dto.EstimateDirection is not ("up" or "down"))
                throw new ArgumentException("Estimate direction must be up or down.");
            if (dto.ReminderFrequency != null &&
                dto.ReminderFrequency is not ("monthly" or "3_months" or "6_months" or "never"))
                throw new ArgumentException("Unsupported valuation reminder frequency.");
        }

        private static void ValidateFundAnnualYieldRate(string? propertyCategory, decimal? annualYieldRate)
        {
            if (!string.Equals(propertyCategory?.Trim(), "fund", StringComparison.OrdinalIgnoreCase))
                return;

            if (!annualYieldRate.HasValue)
                throw new ArgumentException("Annual yield rate is required for a money market fund.");

            if (annualYieldRate.Value < 0m || annualYieldRate.Value > 100m)
                throw new ArgumentException("Annual yield rate must be between 0% and 100%.");
        }

        private static bool IsPhysicalOrBusinessAssetCategory(string? category)
        {
            var cat = category?.Trim().ToLowerInvariant();
            return cat is "car" or "apartment" or "business" or "other" or "somethingelse";
        }

        private static List<AssetValuePointDto> BuildAssetValueHistory(
            Account account, IEnumerable<AccountAssetTransaction> transactions)
        {
            var ordered = transactions
                .OrderBy(t => t.CreatedAt)
                .ThenBy(t => t.Id)
                .ToList();
            var points = new List<AssetValuePointDto>();
            var value = account.InitialBalance;

            if (account.HasExplicitPurchasePrice && account.PurchasePrice > 0 &&
                account.PurchaseDate.HasValue && account.PurchaseDate.Value < account.CreatedAt)
                points.Add(new AssetValuePointDto
                {
                    Date = account.PurchaseDate.Value,
                    Value = account.PurchasePrice.Value
                });

            // The opening balance is recorded at creation. Skip it only if a non-initial
            // valuation was already recorded before creation.
            if (value > 0 && !ordered.Any(t => !t.IsInitialFunding && t.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase) && t.CreatedAt < account.CreatedAt))
                points.Add(new AssetValuePointDto { Date = account.CreatedAt, Value = value });

            foreach (var tx in ordered)
            {
                if (tx.IsInitialFunding) continue;
                switch (tx.Type.ToLowerInvariant())
                {
                    case "valuation":
                        value = tx.Amount;
                        break;
                    case "topup" when account.PropertyCategory == "fund":
                    case "addcapital" when tx.AdjustsMarketValue:
                        value += tx.Amount;
                        break;
                    case "withdraw" when account.PropertyCategory == "fund":
                    case "withdrawcapital" when tx.AdjustsMarketValue:
                        value = Math.Max(0m, value - tx.Amount);
                        break;
                    case "sell":
                        value = 0m;
                        break;
                    default:
                        // Operating income and expenses change cash, not market value.
                        continue;
                }

                // Chart points always reflect when the value-changing movement was recorded (CreatedAt),
                // while TransactionDate remains the user-chosen business date for transaction history & wallet.
                var pointDate = tx.CreatedAt != default ? tx.CreatedAt : tx.TransactionDate;
                if (points.Count > 0 && pointDate < points[^1].Date)
                {
                    pointDate = points[^1].Date;
                }

                if (points.Count > 0 && points[^1].Date == pointDate && points[^1].Value == value)
                    continue;
                points.Add(new AssetValuePointDto { Date = pointDate, Value = value });
            }

            return points;
        }

        public async Task<AssetTransactionDto> AddAssetTransactionAsync(int accountId, string userId, CreateAssetTransactionDto dto)
        {
            var account = await _accountRepo.GetAsync(
                filter: a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: true
            );

            if (account == null)
                throw new KeyNotFoundException("Account not found.");

            if (!IsAssetAccount(account))
                throw new InvalidOperationException("Specified account is not an asset or investment account.");

            if (!IsActiveAccount(account))
                throw new InvalidOperationException("Cannot add transactions to an archived or sold asset.");

            if (_assetTxRepo == null)
                throw new InvalidOperationException("Asset transaction repository is unavailable.");

            if (dto.Amount <= 0)
                throw new ArgumentException("Transaction amount must be strictly greater than zero.");

            var normType = dto.Type?.Trim() ?? "Valuation";

            // Validate known transaction types
            var validTypes = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            {
                "Valuation", "Income", "Expense", "TopUp", "Withdraw", "AddCapital", "WithdrawCapital", "Buy", "Sell"
            };
            if (!validTypes.Contains(normType))
                throw new ArgumentException($"Unknown asset transaction type '{dto.Type}'.");

            if (normType.Equals("Sell", StringComparison.OrdinalIgnoreCase))
            {
                if (dto.IsPartialSale)
                    throw new InvalidOperationException("Partial asset sales are not supported yet. Only full sales are allowed.");

                var existingSale = await _assetTxRepo.GetAllAsync(
                    t => t.AccountId == accountId && t.UserId == userId && !t.IsDeleted && t.Type == "Sell",
                    isTracking: false
                );
                if (existingSale != null && existingSale.Any())
                    throw new InvalidOperationException("This asset has already been sold.");

                if (!dto.FinancialAccountId.HasValue)
                    throw new ArgumentException("A receiving financial wallet must be selected when selling an asset.");
            }

            // Category validation
            var cat = account.PropertyCategory?.ToLowerInvariant();
            if (cat == "fund")
            {
                if (normType.Equals("Income", StringComparison.OrdinalIgnoreCase) ||
                    normType.Equals("Expense", StringComparison.OrdinalIgnoreCase) ||
                    normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                    normType.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase))
                {
                    throw new InvalidOperationException("Transaction type not supported for Money Market Funds. Allowed types: TopUp, Withdraw, Valuation, Buy, Sell.");
                }
            }
            else if (cat is "stocks_crypto" or "stockscrypto")
            {
                if (normType.Equals("TopUp", StringComparison.OrdinalIgnoreCase) ||
                    normType.Equals("Withdraw", StringComparison.OrdinalIgnoreCase) ||
                    normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                    normType.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase))
                {
                    throw new InvalidOperationException("Capital transfers are not supported for stocks or crypto.");
                }
            }
            else if (IsPhysicalOrBusinessAssetCategory(cat))
            {
                if (normType.Equals("TopUp", StringComparison.OrdinalIgnoreCase))
                {
                    normType = "AddCapital";
                }
                else if (normType.Equals("Withdraw", StringComparison.OrdinalIgnoreCase))
                {
                    normType = "WithdrawCapital";
                }
            }

            if (dto.NewAssetValue.HasValue)
            {
                if (dto.NewAssetValue.Value < 0)
                    throw new ArgumentException("Asset market value cannot be negative.");
                if (!IsPhysicalOrBusinessAssetCategory(cat) ||
                    !(normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                      normType.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)))
                {
                    throw new ArgumentException("Optional post-transaction valuation is only supported for Top up and Withdraw capital movements.");
                }
            }

            decimal recoverableCapital = 0m;
            if (normType.Equals("Withdraw", StringComparison.OrdinalIgnoreCase))
            {
                if (dto.Amount > account.Balance)
                {
                    throw new InvalidOperationException($"Withdrawal amount ({dto.Amount:N2} {account.Currency}) cannot exceed available asset balance ({account.Balance:N2} {account.Currency}).");
                }
            }
            else if (normType.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase))
            {
                if (account.TotalInvestedAmount.HasValue)
                {
                    recoverableCapital = Math.Max(0m, account.TotalInvestedAmount.Value);
                }
                else
                {
                    var existingTxs = await _assetTxRepo.GetAllAsync(
                        t => t.AccountId == accountId && t.UserId == userId && !t.IsDeleted,
                        isTracking: false
                    );
                    var baseCap = (account.HasExplicitPurchasePrice ? account.PurchasePrice : null) ?? 0m;
                    var addCap = existingTxs?.Where(t => t.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && !t.IsInitialFunding).Sum(t => t.Amount) ?? 0m;
                    var withCap = existingTxs?.Where(t => t.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount) ?? 0m;
                    recoverableCapital = Math.Max(0m, baseCap + addCap - withCap);
                }

                if (dto.Amount > recoverableCapital)
                {
                    throw new InvalidOperationException($"Withdrawal amount ({dto.Amount:N2} {account.Currency}) cannot exceed recoverable capital ({recoverableCapital:N2} {account.Currency}).");
                }

                if (!dto.NewAssetValue.HasValue)
                {
                    if (dto.Amount > account.Balance)
                    {
                        throw new InvalidOperationException($"Withdrawal amount ({dto.Amount:N2} {account.Currency}) cannot exceed available asset value ({account.Balance:N2} {account.Currency}).");
                    }
                    var currentNetWorthContribution = Math.Max(0m, account.Balance + account.PendingCapitalAdjustment);
                    if (dto.Amount > currentNetWorthContribution)
                    {
                        throw new InvalidOperationException($"Withdrawal amount ({dto.Amount:N2} {account.Currency}) exceeds the asset's current net worth value ({currentNetWorthContribution:N2} {account.Currency}).");
                    }
                }
            }

            // Operating income/expense and capital transfers must always be linked to a financial wallet
            if ((normType.Equals("Income", StringComparison.OrdinalIgnoreCase) ||
                 normType.Equals("Expense", StringComparison.OrdinalIgnoreCase) ||
                 normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                 normType.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)) &&
                !dto.FinancialAccountId.HasValue)
            {
                throw new ArgumentException("A financial wallet account must be selected for this transaction.");
            }

            var txDate = dto.TransactionDate ?? DateTime.UtcNow;
            int? linkedWalletTxId = null;
            decimal? oldValue = null;
            decimal exchangeRate = 1.0m;
            decimal? finAmountRecorded = null;

            Account? finAcc = null;
            decimal? originalFinBalance = null;
            if (dto.FinancialAccountId.HasValue)
            {
                finAcc = await _accountRepo.GetAsync(
                    a => a.Id == dto.FinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: true
                );
                if (finAcc == null)
                    throw new InvalidOperationException("Selected financial account not found.");

                if (!IsActiveAccount(finAcc))
                    throw new InvalidOperationException("Selected financial account is archived or inactive.");

                originalFinBalance = finAcc.Balance;

                if (!IsFinancialAccount(finAcc))
                    throw new InvalidOperationException("Selected account must be a liquid financial account (cash, bank, or e-wallet), not an asset, investment, or precious metal account.");

                var assetCurrency = account.Currency.Trim().ToUpperInvariant();
                var finCurrency = finAcc.Currency.Trim().ToUpperInvariant();

                if (dto.ExchangeRate.HasValue && dto.ExchangeRate.Value > 0)
                {
                    exchangeRate = dto.ExchangeRate.Value;
                }
                else if (string.Equals(assetCurrency, finCurrency, StringComparison.OrdinalIgnoreCase))
                {
                    exchangeRate = 1.0m;
                }
                else
                {
                    if (_metalsService != null)
                    {
                        var rate = await _metalsService.GetExchangeRateAsync(assetCurrency, finCurrency);
                        if (rate.HasValue && rate.Value > 0)
                        {
                            exchangeRate = rate.Value;
                        }
                        else
                        {
                            throw new InvalidOperationException($"Could not determine exchange rate between {assetCurrency} and {finCurrency}. Please provide an explicit exchange rate.");
                        }
                    }
                    else
                    {
                        throw new InvalidOperationException($"Exchange rate service is unavailable to convert from {assetCurrency} to {finCurrency}. Please provide an explicit exchange rate.");
                    }
                }

                finAmountRecorded = Math.Round(dto.Amount * exchangeRate, 2);
                if (finAmountRecorded.Value <= 0)
                    throw new InvalidOperationException("Converted financial account amount must be greater than zero.");

                if (normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) &&
                    finAmountRecorded.Value > finAcc.Balance)
                {
                    throw new InvalidOperationException(
                        $"Insufficient balance in {finAcc.Name}. Available balance is {finAcc.Balance:N2} {finAcc.Currency}, but {finAmountRecorded.Value:N2} {finAcc.Currency} is required.");
                }
            }

            var origBalance = account.Balance;
            var origInvested = account.TotalInvestedAmount;
            var origPendingCapital = account.PendingCapitalAdjustment;
            var origLastVal = account.LastValuationDate;
            var origStatus = account.Status;
            var origSoldDate = account.SoldDate;
            var origSoldPrice = account.SoldPrice;
            var origArchivedAt = account.ArchivedAt;
            var origIsMain = account.IsMain;

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                if (normType.Equals("Valuation", StringComparison.OrdinalIgnoreCase))
                {
                    oldValue = account.Balance;
                    account.Balance = dto.Amount;
                    account.PendingCapitalAdjustment = 0m;
                    account.LastValuationDate = txDate;
                    account.UpdatedAt = DateTime.UtcNow;
                }
                else if (normType.Equals("Income", StringComparison.OrdinalIgnoreCase))
                {
                    if (finAcc != null && _walletTxRepo != null && finAmountRecorded.HasValue)
                    {
                        finAcc.Balance += finAmountRecorded.Value;
                        await _accountRepo.UpdateAsync(finAcc);

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmountRecorded.Value,
                            Currency = finAcc.Currency,
                            ExchangeRate = exchangeRate,
                            Type = "Income",
                            Title = string.IsNullOrWhiteSpace(dto.Title) ? $"إيراد من {account.Name}" : dto.Title,
                            Description = dto.Notes ?? $"إيراد أصل ({account.Name})",
                            Tags = $"asset_income,asset_id:{account.Id}",
                            TransactionDate = txDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }
                }
                else if (normType.Equals("Expense", StringComparison.OrdinalIgnoreCase))
                {
                    if (finAcc != null && _walletTxRepo != null && finAmountRecorded.HasValue)
                    {
                        finAcc.Balance -= finAmountRecorded.Value;
                        await _accountRepo.UpdateAsync(finAcc);

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmountRecorded.Value,
                            Currency = finAcc.Currency,
                            ExchangeRate = exchangeRate,
                            Type = "Expense",
                            Title = string.IsNullOrWhiteSpace(dto.Title) ? $"مصروف تشغيل {account.Name}" : dto.Title,
                            Description = dto.Notes ?? $"مصروف أصل ({account.Name})",
                            Tags = $"asset_expense,asset_id:{account.Id}",
                            TransactionDate = txDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }
                }
                else if (normType.Equals("TopUp", StringComparison.OrdinalIgnoreCase))
                {
                    account.Balance += dto.Amount;
                    account.TotalInvestedAmount = (account.TotalInvestedAmount ?? 0) + dto.Amount;
                    account.UpdatedAt = DateTime.UtcNow;

                    if (finAcc != null && _walletTxRepo != null && finAmountRecorded.HasValue)
                    {
                        finAcc.Balance -= finAmountRecorded.Value;
                        await _accountRepo.UpdateAsync(finAcc);

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmountRecorded.Value,
                            Currency = finAcc.Currency,
                            ExchangeRate = exchangeRate,
                            Type = "Withdrawal",
                            Title = string.IsNullOrWhiteSpace(dto.Title) ? $"إيداع في {account.Name}" : dto.Title,
                            Description = "تحويل استثمار إلى الصندوق - لا يُحسب كمصروف استهلاكي",
                            Tags = $"asset_transfer,asset_topup,asset_id:{account.Id}",
                            TransactionDate = txDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }
                }
                else if (normType.Equals("Withdraw", StringComparison.OrdinalIgnoreCase))
                {
                    account.Balance = Math.Max(0, account.Balance - dto.Amount);
                    if (account.TotalInvestedAmount.HasValue)
                    {
                        account.TotalInvestedAmount = Math.Max(0, account.TotalInvestedAmount.Value - dto.Amount);
                    }
                    account.UpdatedAt = DateTime.UtcNow;

                    if (finAcc != null && _walletTxRepo != null && finAmountRecorded.HasValue)
                    {
                        finAcc.Balance += finAmountRecorded.Value;
                        await _accountRepo.UpdateAsync(finAcc);

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmountRecorded.Value,
                            Currency = finAcc.Currency,
                            ExchangeRate = exchangeRate,
                            Type = "Deposit",
                            Title = string.IsNullOrWhiteSpace(dto.Title) ? $"استرداد من {account.Name}" : dto.Title,
                            Description = "استرداد من الصندوق - لا يُحسب كدخل اعتيادي",
                            Tags = $"asset_transfer,asset_withdraw,asset_id:{account.Id}",
                            TransactionDate = txDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }
                }
                else if (normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase))
                {
                    // Capital deposit increases invested capital and asset displayed value directly; PendingCapitalAdjustment is untouched to avoid double-counting.
                    var baseInvested = account.TotalInvestedAmount ?? (account.HasExplicitPurchasePrice ? account.PurchasePrice ?? 0m : 0m);
                    account.TotalInvestedAmount = baseInvested + dto.Amount;
                    if (!dto.NewAssetValue.HasValue)
                    {
                        oldValue = account.Balance;
                        account.Balance += dto.Amount;
                    }
                    account.UpdatedAt = DateTime.UtcNow;

                    if (finAcc != null && _walletTxRepo != null && finAmountRecorded.HasValue)
                    {
                        finAcc.Balance -= finAmountRecorded.Value;
                        await _accountRepo.UpdateAsync(finAcc);

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmountRecorded.Value,
                            Currency = finAcc.Currency,
                            ExchangeRate = exchangeRate,
                            Type = "Withdrawal",
                            Title = string.IsNullOrWhiteSpace(dto.Title) ? $"إضافة رأس مال إلى {account.Name}" : dto.Title,
                            Description = "إضافة رأس مال - لا يُحسب كمصروف استهلاكي",
                            Tags = $"asset_capital,asset_inject,asset_id:{account.Id}",
                            TransactionDate = txDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }
                }
                else if (normType.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase))
                {
                    // Capital withdrawal decreases recoverable capital and asset displayed value directly; PendingCapitalAdjustment is untouched to avoid double-counting.
                    account.TotalInvestedAmount = Math.Max(0, recoverableCapital - dto.Amount);
                    if (!dto.NewAssetValue.HasValue)
                    {
                        oldValue = account.Balance;
                        account.Balance = Math.Max(0, account.Balance - dto.Amount);
                    }
                    account.UpdatedAt = DateTime.UtcNow;

                    if (finAcc != null && _walletTxRepo != null && finAmountRecorded.HasValue)
                    {
                        finAcc.Balance += finAmountRecorded.Value;
                        await _accountRepo.UpdateAsync(finAcc);

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmountRecorded.Value,
                            Currency = finAcc.Currency,
                            ExchangeRate = exchangeRate,
                            Type = "Deposit",
                            Title = string.IsNullOrWhiteSpace(dto.Title) ? $"سحب رأس مال من {account.Name}" : dto.Title,
                            Description = "سحب رأس مال - لا يُحسب كدخل اعتيادي",
                            Tags = $"asset_capital,asset_withdraw,asset_id:{account.Id}",
                            TransactionDate = txDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }
                }
                else if (normType.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                {
                    oldValue = account.Balance;

                    if (finAcc != null && _walletTxRepo != null && finAmountRecorded.HasValue)
                    {
                        finAcc.Balance += finAmountRecorded.Value;
                        await _accountRepo.UpdateAsync(finAcc);

                        var walletTx = new WalletTransaction
                        {
                            UserId = userId,
                            AccountId = finAcc.Id,
                            Amount = finAmountRecorded.Value,
                            Currency = finAcc.Currency,
                            ExchangeRate = exchangeRate,
                            Type = "Deposit",
                            Title = string.IsNullOrWhiteSpace(dto.Title) ? $"حصيلة بيع {account.Name}" : dto.Title,
                            Description = "حصيلة بيع أصل - لا تُحسب كدخل اعتيادي",
                            Tags = $"asset_sale,asset_id:{account.Id}",
                            TransactionDate = txDate,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _walletTxRepo.CreateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                        linkedWalletTxId = walletTx.Id;
                    }

                    account.Balance = 0;
                    account.Status = "sold";
                    account.SoldDate = txDate;
                    account.SoldPrice = dto.Amount;
                    account.ArchivedAt = DateTime.UtcNow;
                    account.IsMain = false;
                    account.UpdatedAt = DateTime.UtcNow;
                }

                var defaultTitle = normType switch
                {
                    "Valuation" => "تحديث القيمة",
                    "Income" => $"إيراد من {account.Name}",
                    "Expense" => $"مصروف تشغيل {account.Name}",
                    "TopUp" => $"إيداع في {account.Name}",
                    "Withdraw" => $"استرداد من {account.Name}",
                    "AddCapital" => "إضافة رأس مال",
                    "WithdrawCapital" => "سحب للمحفظة",
                    "Sell" => $"بيع {account.Name}",
                    _ => normType
                };

                var assetTx = new AccountAssetTransaction
                {
                    AccountId = accountId,
                    UserId = userId,
                    Type = normType,
                    Amount = dto.Amount,
                    OldValue = oldValue,
                    ExchangeRate = exchangeRate,
                    FinancialAccountAmount = finAmountRecorded,
                    Currency = account.Currency,
                    FinancialAccountCurrency = finAcc?.Currency,
                    TransactionDate = txDate,
                    Title = string.IsNullOrWhiteSpace(dto.Title) ? defaultTitle : dto.Title,
                    Notes = dto.Notes,
                    FinancialAccountId = dto.FinancialAccountId,
                    LinkedWalletTransactionId = linkedWalletTxId,
                    AdjustsMarketValue = !dto.NewAssetValue.HasValue &&
                                         (normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                                          normType.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)),
                    CreatedAt = DateTime.UtcNow
                };

                await _assetTxRepo.CreateAsync(assetTx);
                await _assetTxRepo.SaveAsync();

                if (dto.NewAssetValue.HasValue)
                {
                    var oldMarketValue = account.Balance;
                    account.Balance = dto.NewAssetValue.Value;
                    account.PendingCapitalAdjustment = 0m;
                    account.LastValuationDate = txDate;
                    account.UpdatedAt = DateTime.UtcNow;

                    var valuationTx = new AccountAssetTransaction
                    {
                        AccountId = accountId,
                        UserId = userId,
                        Type = "Valuation",
                        Amount = dto.NewAssetValue.Value,
                        OldValue = oldMarketValue,
                        ExchangeRate = 1.0m,
                        Currency = account.Currency,
                        TransactionDate = txDate,
                        Title = "تحديث القيمة السوقية",
                        Notes = string.IsNullOrWhiteSpace(dto.Notes)
                            ? (normType.Equals("AddCapital", StringComparison.OrdinalIgnoreCase)
                                ? "تحديث القيمة بعد إضافة رأس مال"
                                : "تحديث القيمة بعد سحب رأس مال")
                            : dto.Notes,
                        LinkedAssetTransactionId = assetTx.Id,
                        CreatedAt = DateTime.UtcNow
                    };
                    await _assetTxRepo.CreateAsync(valuationTx);
                    await _assetTxRepo.SaveAsync();

                    assetTx.LinkedAssetTransactionId = valuationTx.Id;
                    await _assetTxRepo.UpdateAsync(assetTx);
                    await _assetTxRepo.SaveAsync();
                }

                await _accountRepo.UpdateAsync(account);
                await _accountRepo.SaveAsync();

                if (dbTx != null)
                {
                    await _accountRepo.CommitTransactionAsync();
                    await dbTx.DisposeAsync();
                }

                return new AssetTransactionDto
                {
                    Id = assetTx.Id,
                    AccountId = assetTx.AccountId,
                    Type = assetTx.Type,
                    Amount = assetTx.Amount,
                    OldValue = assetTx.OldValue,
                    ExchangeRate = assetTx.ExchangeRate,
                    FinancialAccountAmount = assetTx.FinancialAccountAmount,
                    Currency = assetTx.Currency,
                    FinancialAccountCurrency = assetTx.FinancialAccountCurrency,
                    TransactionDate = assetTx.TransactionDate,
                    Title = assetTx.Title,
                    Notes = assetTx.Notes,
                    FinancialAccountId = assetTx.FinancialAccountId,
                    FinancialAccountName = finAcc?.Name,
                    LinkedWalletTransactionId = assetTx.LinkedWalletTransactionId,
                    LinkedAssetTransactionId = assetTx.LinkedAssetTransactionId,
                    CreatedAt = assetTx.CreatedAt
                };
            }
            catch
            {
                account.Balance = origBalance;
                account.TotalInvestedAmount = origInvested;
                account.PendingCapitalAdjustment = origPendingCapital;
                account.LastValuationDate = origLastVal;
                account.Status = origStatus;
                account.SoldDate = origSoldDate;
                account.SoldPrice = origSoldPrice;
                account.ArchivedAt = origArchivedAt;
                account.IsMain = origIsMain;
                if (finAcc != null && originalFinBalance.HasValue)
                {
                    finAcc.Balance = originalFinBalance.Value;
                }
                if (dbTx != null)
                {
                    await _accountRepo.RollbackTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                throw;
            }
        }

        public async Task<bool> DeleteAssetTransactionAsync(int accountId, int transactionId, string userId)
        {
            if (_assetTxRepo == null) return false;

            var tx = await _assetTxRepo.GetAsync(
                t => t.Id == transactionId && t.AccountId == accountId && t.UserId == userId && !t.IsDeleted,
                isTracking: true
            );

            if (tx == null) return false;

            var account = await _accountRepo.GetAsync(
                a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: true
            );

            if (account == null || !IsAssetAccount(account)) return false;

            if (tx.IsInitialFunding)
            {
                throw new InvalidOperationException("Initial funding transaction cannot be deleted directly. Delete or archive the asset instead.");
            }

            var origStatus = account.Status;
            var origSoldDate = account.SoldDate;
            var origSoldPrice = account.SoldPrice;
            var origArchivedAt = account.ArchivedAt;
            var origBalance = account.Balance;
            Account? reversedFinAcc = null;
            decimal? origFinBalance = null;

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                if (tx.LinkedWalletTransactionId.HasValue && _walletTxRepo != null)
                {
                    var walletTx = await _walletTxRepo.GetAsync(
                        w => w.Id == tx.LinkedWalletTransactionId.Value && w.UserId == userId && !w.IsDeleted,
                        isTracking: true
                    );

                    if (walletTx != null)
                    {
                        if (tx.FinancialAccountId.HasValue)
                        {
                            var finAcc = await _accountRepo.GetAsync(
                                a => a.Id == tx.FinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                                isTracking: true
                            );

                            if (finAcc != null)
                            {
                                reversedFinAcc = finAcc;
                                origFinBalance = finAcc.Balance;
                                decimal finReversalAmount = tx.FinancialAccountAmount ?? walletTx.Amount;
                                if (walletTx.Type.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase) ||
                                    walletTx.Type.Equals("Expense", StringComparison.OrdinalIgnoreCase))
                                {
                                    finAcc.Balance += finReversalAmount;
                                }
                                else if (walletTx.Type.Equals("Deposit", StringComparison.OrdinalIgnoreCase) ||
                                         walletTx.Type.Equals("Income", StringComparison.OrdinalIgnoreCase))
                                {
                                    finAcc.Balance -= finReversalAmount;
                                }
                                await _accountRepo.UpdateAsync(finAcc);
                            }
                        }

                        walletTx.IsDeleted = true;
                        walletTx.UpdatedAt = DateTime.UtcNow;
                        await _walletTxRepo.UpdateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                    }
                }

                tx.IsDeleted = true;
                tx.UpdatedAt = DateTime.UtcNow;
                await _assetTxRepo.UpdateAsync(tx);

                int? deletedLinkedValuationId = null;
                if (tx.LinkedAssetTransactionId.HasValue)
                {
                    var linkedAssetTx = await _assetTxRepo.GetAsync(
                        t => t.Id == tx.LinkedAssetTransactionId.Value && t.AccountId == accountId && t.UserId == userId && !t.IsDeleted,
                        isTracking: true
                    );
                    if (linkedAssetTx != null)
                    {
                        if ((tx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                             tx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)) &&
                            linkedAssetTx.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase))
                        {
                            linkedAssetTx.IsDeleted = true;
                            linkedAssetTx.UpdatedAt = DateTime.UtcNow;
                            deletedLinkedValuationId = linkedAssetTx.Id;
                            await _assetTxRepo.UpdateAsync(linkedAssetTx);
                        }
                        else
                        {
                            linkedAssetTx.LinkedAssetTransactionId = null;
                            linkedAssetTx.UpdatedAt = DateTime.UtcNow;
                            await _assetTxRepo.UpdateAsync(linkedAssetTx);
                        }
                    }
                }
                await _assetTxRepo.SaveAsync();

                // Operating Income and Expense never affect the asset's market value or invested capital
                if (tx.Type.Equals("Income", StringComparison.OrdinalIgnoreCase) ||
                    tx.Type.Equals("Expense", StringComparison.OrdinalIgnoreCase))
                {
                    if (dbTx != null)
                    {
                        await _accountRepo.CommitTransactionAsync();
                        await dbTx.DisposeAsync();
                    }
                    return true;
                }

                // Reconstruct asset state in recording order (CreatedAt, then Id) from remaining non-deleted transactions
                var remainingTxs = await _assetTxRepo.GetAllAsync(
                    filter: t => t.AccountId == accountId && t.UserId == userId && !t.IsDeleted && t.Id != transactionId && (!deletedLinkedValuationId.HasValue || t.Id != deletedLinkedValuationId.Value),
                    orderBy: q => q.OrderBy(t => t.CreatedAt).ThenBy(t => t.Id),
                    isTracking: false
                );

                var activeSale = remainingTxs
                    .Where(t => t.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                    .OrderByDescending(t => t.TransactionDate)
                    .ThenByDescending(t => t.Id)
                    .FirstOrDefault();
                if (activeSale != null)
                {
                    account.Balance = 0;
                    account.Status = "sold";
                    account.SoldDate = activeSale.TransactionDate;
                    account.SoldPrice = activeSale.Amount;
                    account.ArchivedAt ??= DateTime.UtcNow;
                }
                else
                {
                    account.Status = "active";
                    account.SoldDate = null;
                    account.SoldPrice = null;
                    account.ArchivedAt = null;
                    if (!string.IsNullOrEmpty(account.Note) && account.Note.Contains("[Sold / تم البيع]"))
                    {
                        account.Note = account.Note.Replace("[Sold / تم البيع]", "").Trim();
                    }

                    var latestValuation = remainingTxs
                        .Where(t => t.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase))
                        .OrderByDescending(t => t.CreatedAt)
                        .ThenByDescending(t => t.Id)
                        .FirstOrDefault();

                    decimal currentVal;
                    if (latestValuation != null)
                    {
                        currentVal = latestValuation.Amount;
                        account.LastValuationDate = latestValuation.TransactionDate;

                        var subsequentTxs = remainingTxs
                            .Where(t => t.CreatedAt > latestValuation.CreatedAt ||
                                        (t.CreatedAt == latestValuation.CreatedAt && t.Id > latestValuation.Id))
                            .OrderBy(t => t.CreatedAt)
                            .ThenBy(t => t.Id);

                        foreach (var subTx in subsequentTxs)
                        {
                            if (subTx.IsInitialFunding) continue;
                            if ((subTx.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) && account.PropertyCategory == "fund") ||
                                (subTx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && subTx.AdjustsMarketValue))
                            {
                                currentVal += subTx.Amount;
                            }
                            else if ((subTx.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase) && account.PropertyCategory == "fund") ||
                                     (subTx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase) && subTx.AdjustsMarketValue))
                            {
                                currentVal = Math.Max(0, currentVal - subTx.Amount);
                            }
                        }
                    }
                    else if (tx.Type.Equals("Sell", StringComparison.OrdinalIgnoreCase) && tx.OldValue.HasValue)
                    {
                        currentVal = tx.OldValue.Value;
                        account.LastValuationDate = account.PurchaseDate ?? account.CreatedAt;
                    }
                    else
                    {
                        currentVal = account.InitialBalance > 0
                            ? account.InitialBalance
                            : (account.PurchasePrice ?? 0m);
                        account.LastValuationDate = account.PurchaseDate ?? account.CreatedAt;

                        foreach (var remTx in remainingTxs)
                        {
                            if (remTx.IsInitialFunding) continue;
                            if ((remTx.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) && account.PropertyCategory == "fund") ||
                                (remTx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && remTx.AdjustsMarketValue))
                            {
                                currentVal += remTx.Amount;
                            }
                            else if ((remTx.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase) && account.PropertyCategory == "fund") ||
                                     (remTx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase) && remTx.AdjustsMarketValue))
                            {
                                currentVal = Math.Max(0, currentVal - remTx.Amount);
                            }
                        }
                    }

                    account.Balance = currentVal;

                    // Recompute PendingCapitalAdjustment for the 4 physical/business categories
                    if (IsPhysicalOrBusinessAssetCategory(account.PropertyCategory))
                    {
                        var pendingDelta = 0m;
                        var postValTxs = latestValuation != null
                            ? remainingTxs.Where(t => t.CreatedAt > latestValuation.CreatedAt ||
                                                      (t.CreatedAt == latestValuation.CreatedAt && t.Id > latestValuation.Id))
                            : remainingTxs;
                        foreach (var capTx in postValTxs)
                        {
                            if (capTx.IsInitialFunding || capTx.AdjustsMarketValue) continue;
                            if (capTx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase))
                                pendingDelta += capTx.Amount;
                            else if (capTx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase))
                                pendingDelta -= capTx.Amount;
                        }
                        account.PendingCapitalAdjustment = pendingDelta;
                    }
                }

                if (account.PropertyCategory == "fund")
                {
                    var baseCapital = (account.HasExplicitPurchasePrice ? account.PurchasePrice : null) ?? 0m;
                    var totalTopUps = remainingTxs.Where(t => t.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) && !t.IsInitialFunding).Sum(t => t.Amount);
                    var totalWithdrawals = remainingTxs.Where(t => t.Type.Equals("Withdraw", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
                    account.TotalInvestedAmount = (account.HasExplicitPurchasePrice || totalTopUps > 0)
                        ? Math.Max(0, baseCapital + totalTopUps - totalWithdrawals)
                        : null;
                }
                else if (IsPhysicalOrBusinessAssetCategory(account.PropertyCategory))
                {
                    var baseCapital = (account.HasExplicitPurchasePrice ? account.PurchasePrice : null) ?? 0m;
                    var totalAddCap = remainingTxs.Where(t => t.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) && !t.IsInitialFunding).Sum(t => t.Amount);
                    var totalWithCap = remainingTxs.Where(t => t.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase)).Sum(t => t.Amount);
                    account.TotalInvestedAmount = (account.HasExplicitPurchasePrice || totalAddCap > 0)
                        ? Math.Max(0, baseCapital + totalAddCap - totalWithCap)
                        : null;
                }

                account.UpdatedAt = DateTime.UtcNow;
                await _accountRepo.UpdateAsync(account);
                await _accountRepo.SaveAsync();

                if (dbTx != null)
                {
                    await _accountRepo.CommitTransactionAsync();
                    await dbTx.DisposeAsync();
                }

                return true;
            }
            catch
            {
                account.Status = origStatus;
                account.SoldDate = origSoldDate;
                account.SoldPrice = origSoldPrice;
                account.ArchivedAt = origArchivedAt;
                account.Balance = origBalance;
                if (reversedFinAcc != null && origFinBalance.HasValue)
                {
                    reversedFinAcc.Balance = origFinBalance.Value;
                }
                if (dbTx != null)
                {
                    await _accountRepo.RollbackTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                throw;
            }
        }

        public async Task<bool> DeleteAssetWithOptionAsync(int accountId, string userId, DeleteAssetRequestDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto?.Option))
                throw new ArgumentException("Deletion option is required. Allowed options are 'transferToDefault' and 'writeOff'.");

            var normOption = dto.Option.Trim();
            if (!normOption.Equals("transferToDefault", StringComparison.OrdinalIgnoreCase) &&
                !normOption.Equals("writeOff", StringComparison.OrdinalIgnoreCase))
            {
                throw new ArgumentException($"Invalid deletion option '{dto.Option}'. Allowed options are 'transferToDefault' and 'writeOff'.");
            }

            var account = await _accountRepo.GetAsync(
                filter: a => a.Id == accountId && a.UserId == userId && !a.IsDeleted,
                isTracking: true
            );

            if (account == null) return false;

            if (!IsAssetAccount(account))
                throw new InvalidOperationException("Specified account is not an asset or investment account.");

            if (!IsActiveAccount(account))
                throw new InvalidOperationException("Asset is already sold or archived.");

            Account? targetFinAcc = null;
            decimal rate = 1.0m;
            decimal transferAmount = account.Balance;
            var now = DateTime.UtcNow;

            if (normOption.Equals("transferToDefault", StringComparison.OrdinalIgnoreCase))
            {
                if (account.Balance <= 0)
                    throw new InvalidOperationException("Asset current value is zero. Cannot transfer proceeds to default wallet.");

                if (dto.ExpectedAssetValue.HasValue && Math.Round(account.Balance, 2) != Math.Round(dto.ExpectedAssetValue.Value, 2))
                    throw new InvalidOperationException("Asset value has changed since preview. Please reopen the alert to see the updated amount.");

                var hasSale = _assetTxRepo != null && ((await _assetTxRepo.GetAllAsync(
                    t => t.AccountId == accountId && t.Type == "Sell" && !t.IsDeleted, isTracking: false))?.Any() == true);
                if (hasSale)
                    throw new InvalidOperationException("This asset has already been sold.");

                if (dto.TargetFinancialAccountId.HasValue)
                {
                    targetFinAcc = await _accountRepo.GetAsync(
                        a => a.Id == dto.TargetFinancialAccountId.Value && a.UserId == userId && !a.IsDeleted,
                        isTracking: true);

                    if (targetFinAcc == null)
                        throw new ArgumentException($"Target financial account with ID {dto.TargetFinancialAccountId.Value} was not found.");

                    if (!IsActiveAccount(targetFinAcc))
                        throw new InvalidOperationException("Target financial account is archived or inactive.");

                    if (!IsFinancialAccount(targetFinAcc))
                        throw new InvalidOperationException("Target account must be a liquid financial account (cash, bank, or e-wallet).");
                }
                else
                {
                    var mains = await _accountRepo.GetAllAsync(
                        a => a.UserId == userId && a.IsMain && !a.IsDeleted &&
                             (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active"),
                        isTracking: true);
                    targetFinAcc = mains?.FirstOrDefault(IsFinancialAccount);

                    if (targetFinAcc == null)
                    {
                        throw new InvalidOperationException("No eligible default financial wallet found. Please set a liquid cash, bank, or e-wallet account as your default wallet.");
                    }
                }

                if (_walletTxRepo == null || _assetTxRepo == null)
                    throw new InvalidOperationException("Transaction repositories are unavailable.");

                var assetCurrency = account.Currency.Trim().ToUpperInvariant();
                var targetCurrency = targetFinAcc.Currency.Trim().ToUpperInvariant();

                if (dto.ExchangeRate.HasValue && dto.ExchangeRate.Value > 0)
                {
                    if (dto.ExpectedExchangeRate.HasValue && Math.Abs(dto.ExchangeRate.Value - dto.ExpectedExchangeRate.Value) > 0.0001m)
                        throw new InvalidOperationException("Exchange rate has changed since preview. Please review and try again.");

                    if (!string.Equals(assetCurrency, targetCurrency, StringComparison.OrdinalIgnoreCase) &&
                        dto.ExpectedExchangeRate.HasValue &&
                        _metalsService != null)
                    {
                        var liveRate = await _metalsService.GetExchangeRateAsync(assetCurrency, targetCurrency);
                        if (!liveRate.HasValue || liveRate.Value <= 0 ||
                            Math.Abs(liveRate.Value - dto.ExpectedExchangeRate.Value) / dto.ExpectedExchangeRate.Value > 0.02m)
                        {
                            throw new InvalidOperationException($"Exchange rate between {assetCurrency} and {targetCurrency} changed or became unavailable since preview.");
                        }
                    }

                    rate = dto.ExchangeRate.Value;
                    transferAmount = Math.Round(account.Balance * rate, 2);
                }
                else if (!string.Equals(assetCurrency, targetCurrency, StringComparison.OrdinalIgnoreCase))
                {
                    if (_metalsService != null)
                    {
                        var computedRate = await _metalsService.GetExchangeRateAsync(assetCurrency, targetCurrency);
                        if (computedRate.HasValue && computedRate.Value > 0)
                        {
                            rate = computedRate.Value;
                            transferAmount = Math.Round(account.Balance * rate, 2);
                        }
                        else
                        {
                            throw new InvalidOperationException($"Could not determine exchange rate between {assetCurrency} and {targetCurrency} for liquidation.");
                        }
                    }
                    else
                    {
                        throw new InvalidOperationException($"Exchange rate service is unavailable to convert from {assetCurrency} to {targetCurrency}.");
                    }
                }

                if (transferAmount <= 0)
                    throw new InvalidOperationException("Converted proceeds amount must be greater than zero.");
            }

            var origAssetBalance = account.Balance;
            var origAssetStatus = account.Status;
            var origSoldDate = account.SoldDate;
            var origSoldPrice = account.SoldPrice;
            var origArchivedAt = account.ArchivedAt;
            var origIsDeleted = account.IsDeleted;
            var origIsMain = account.IsMain;
            var origFinBalance = targetFinAcc?.Balance;

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                if (normOption.Equals("transferToDefault", StringComparison.OrdinalIgnoreCase) && targetFinAcc != null)
                {
                    var salePrice = account.Balance;
                    targetFinAcc.Balance += transferAmount;
                    await _accountRepo.UpdateAsync(targetFinAcc);

                    var walletTx = new WalletTransaction
                    {
                        UserId = userId,
                        AccountId = targetFinAcc.Id,
                        Amount = transferAmount,
                        Currency = targetFinAcc.Currency,
                        ExchangeRate = rate,
                        Type = "Deposit",
                        Title = $"حصيلة بيع {account.Name}",
                        Description = "حصيلة بيع أصل بالقيمة الحالية - لا تُحسب كدخل اعتيادي",
                        Tags = $"asset_sale,asset_liquidation,asset_id:{account.Id}",
                        TransactionDate = now,
                        CreatedAt = now
                    };
                    await _walletTxRepo!.CreateAsync(walletTx);
                    await _walletTxRepo.SaveAsync();

                    var saleAssetTx = new AccountAssetTransaction
                    {
                        AccountId = account.Id,
                        UserId = userId,
                        Type = "Sell",
                        Amount = salePrice,
                        OldValue = salePrice,
                        ExchangeRate = rate,
                        FinancialAccountAmount = transferAmount,
                        Currency = account.Currency,
                        FinancialAccountCurrency = targetFinAcc.Currency,
                        TransactionDate = now,
                        Title = $"بيع {account.Name}",
                        Notes = "بيع بالقيمة الحالية ونقل للمحفظة الافتراضية",
                        FinancialAccountId = targetFinAcc.Id,
                        LinkedWalletTransactionId = walletTx.Id,
                        CreatedAt = now
                    };
                    await _assetTxRepo!.CreateAsync(saleAssetTx);
                    await _assetTxRepo.SaveAsync();

                    account.Balance = 0;
                    account.Status = "sold";
                    account.SoldDate = now;
                    account.SoldPrice = salePrice;
                    account.ArchivedAt = now;
                    account.IsMain = false;
                    account.IsDeleted = false;
                    account.UpdatedAt = now;
                }
                else
                {
                    // writeOff: preserve history if asset has any transactions/links; otherwise soft-delete
                    bool hasAssetTxs = _assetTxRepo != null && ((await _assetTxRepo.GetAllAsync(
                        t => t.AccountId == accountId && t.UserId == userId && !t.IsDeleted,
                        isTracking: false))?.Any() == true);
                    string assetTag = $"asset_id:{accountId}";
                    bool hasWalletLinks = _walletTxRepo != null && ((await _walletTxRepo.GetAllAsync(
                        w => w.UserId == userId && !w.IsDeleted &&
                             (w.AccountId == accountId || w.ToAccountId == accountId ||
                              (w.Tags != null && w.Tags.Contains(assetTag))),
                        isTracking: false))?.Any() == true);

                    account.Balance = 0;
                    account.Status = "removed";
                    account.ArchivedAt = now;
                    account.IsMain = false;
                    account.IsDeleted = !(hasAssetTxs || hasWalletLinks);
                    account.UpdatedAt = now;
                }

                await _accountRepo.UpdateAsync(account);
                await _accountRepo.SaveAsync();

                if (dbTx != null)
                {
                    await _accountRepo.CommitTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                return true;
            }
            catch
            {
                account.Balance = origAssetBalance;
                account.Status = origAssetStatus;
                account.SoldDate = origSoldDate;
                account.SoldPrice = origSoldPrice;
                account.ArchivedAt = origArchivedAt;
                account.IsDeleted = origIsDeleted;
                account.IsMain = origIsMain;
                if (targetFinAcc != null && origFinBalance.HasValue)
                {
                    targetFinAcc.Balance = origFinBalance.Value;
                }
                if (dbTx != null)
                {
                    await _accountRepo.RollbackTransactionAsync();
                    await dbTx.DisposeAsync();
                }
                throw;
            }
        }

        private async Task RefreshMetalAccountValuationAsync(Account account)
        {
            decimal totalGrams = 0m;
            decimal totalMarketVal = 0m;
            decimal totalCostBasis = 0m;
            bool hasAnyCreatedTransactions = false;
            bool usedMarketPrice = false;
            bool usedCostBasis = false;

            if (_metalTxRepo != null)
            {
                var allTxs = await _metalTxRepo.GetAllAsync(t => t.AccountId == account.Id, isTracking: false);
                if (allTxs != null && allTxs.Any())
                {
                    hasAnyCreatedTransactions = true;
                    var activeTxs = allTxs.Where(t => !t.IsDeleted).ToList();
                    if (activeTxs.Any())
                    {
                        var karats = activeTxs.Select(t => t.Karat).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
                        foreach (var karat in karats)
                        {
                            var inv = ComputeKaratInventory(karat, activeTxs, account.Currency);
                            totalGrams += inv.RemainingGrams;
                            totalCostBasis += inv.RemainingCostBasis;

                            if (inv.RemainingGrams > 0)
                            {
                                decimal pricePerGram = 0m;
                                if (_metalsService != null)
                                {
                                    pricePerGram = await _metalsService.GetMetalPricePerGramAsync(account.Type, karat, account.Currency);
                                }
                                if (pricePerGram > 0)
                                {
                                    totalMarketVal += Math.Round(inv.RemainingGrams * pricePerGram, 2);
                                    usedMarketPrice = true;
                                }
                                else if (inv.RemainingCostBasis > 0)
                                {
                                    // Use purchase cost basis as temporary valuation for karat with missing market price
                                    totalMarketVal += Math.Round(inv.RemainingCostBasis, 2);
                                    usedCostBasis = true;
                                }
                            }
                        }
                    }
                }
            }

            if (!hasAnyCreatedTransactions && account.MetalWeightGrams.HasValue && account.MetalWeightGrams.Value > 0)
            {
                // Fallback to scalar fields ONLY for legacy accounts that have NEVER had any metal transactions created
                totalGrams = account.MetalWeightGrams.Value;
                var karat = account.MetalKarat ?? (account.Type == "gold" ? "21" : "925");
                var pricePerGram = _metalsService != null
                    ? await _metalsService.GetMetalPricePerGramAsync(account.Type, karat, account.Currency)
                    : 0m;
                totalCostBasis = Math.Round(totalGrams * (account.MetalPurchasePricePerGram ?? 0m), 2);
                if (pricePerGram > 0)
                {
                    totalMarketVal = Math.Round(totalGrams * pricePerGram, 2);
                    usedMarketPrice = true;
                }
                else if (totalCostBasis > 0)
                {
                    totalMarketVal = totalCostBasis;
                    usedCostBasis = true;
                }
            }

            // CRITICAL: Card balance is ALWAYS equal to the sum of remaining quantities' valuations
            // When total weight reaches zero, balance is definitively zero.
            if (totalGrams <= 0m)
            {
                account.Balance = 0m;
                account.MetalWeightGrams = 0m;
            }
            else
            {
                account.Balance = Math.Round(totalMarketVal, 2);
                account.MetalWeightGrams = totalGrams;
            }

            var method = totalGrams <= 0 ? "zero"
                : usedMarketPrice && usedCostBasis ? "mixed"
                : usedMarketPrice ? "market"
                : usedCostBasis ? "cost_basis" : "unavailable";
            await RecordMetalValuationAsync(account, account.Balance, totalGrams, method);
        }

        private sealed class KaratInventoryResult
        {
            public string Karat { get; set; } = string.Empty;
            public decimal RemainingGrams { get; set; }
            public decimal RemainingCostBasis { get; set; }
            public decimal CurrentAvgCostPerGram => RemainingGrams > 0 ? Math.Round(RemainingCostBasis / RemainingGrams, 4) : 0m;
            public Dictionary<int, (decimal CostBasis, decimal? RealizedPnL)> TransactionCalculations { get; set; } = new();
        }

        private static KaratInventoryResult ComputeKaratInventory(string karat, IEnumerable<AccountMetalTransaction> txs, string accountCurrency)
        {
            var sorted = txs
                .Where(t => string.Equals(t.Karat, karat, StringComparison.OrdinalIgnoreCase))
                .OrderBy(t => t.TransactionDate)
                .ThenBy(t => t.CreatedAt)
                .ThenBy(t => t.Id)
                .ToList();

            var result = new KaratInventoryResult { Karat = karat };
            decimal remainingGrams = 0m;
            decimal remainingCostBasis = 0m;

            foreach (var t in sorted)
            {
                var normType = t.Type.Trim();
                var rate = t.ExchangeRateToAccountCurrency > 0 ? t.ExchangeRateToAccountCurrency : 1.0m;
                var amountInAccountCurr = Math.Round(t.TotalAmount * rate, 2);

                if (normType.Equals("Buy", StringComparison.OrdinalIgnoreCase))
                {
                    remainingGrams += t.WeightGrams;
                    remainingCostBasis += amountInAccountCurr;
                    result.TransactionCalculations[t.Id] = (amountInAccountCurr, null);
                }
                else if (normType.Equals("Sell", StringComparison.OrdinalIgnoreCase))
                {
                    decimal soldGrams = t.WeightGrams;
                    decimal costBasisForSold;

                    if (remainingGrams <= 0)
                    {
                        costBasisForSold = 0m;
                    }
                    else if (soldGrams >= remainingGrams)
                    {
                        costBasisForSold = remainingCostBasis;
                        remainingGrams = 0m;
                        remainingCostBasis = 0m;
                    }
                    else
                    {
                        decimal currentAvgCost = remainingCostBasis / remainingGrams;
                        costBasisForSold = Math.Round(soldGrams * currentAvgCost, 2);
                        remainingGrams -= soldGrams;
                        remainingCostBasis -= costBasisForSold;
                        if (remainingGrams <= 0 || remainingCostBasis < 0)
                        {
                            remainingGrams = 0m;
                            remainingCostBasis = 0m;
                        }
                    }

                    decimal proceedsInAccountCurr = amountInAccountCurr;
                    decimal realizedPnL = proceedsInAccountCurr - costBasisForSold;
                    result.TransactionCalculations[t.Id] = (costBasisForSold, realizedPnL);
                }
                else if (normType.Equals("Disposal", StringComparison.OrdinalIgnoreCase))
                {
                    decimal disposedGrams = t.WeightGrams;
                    decimal costBasisForDisposed;

                    if (remainingGrams <= 0)
                    {
                        costBasisForDisposed = 0m;
                    }
                    else if (disposedGrams >= remainingGrams)
                    {
                        costBasisForDisposed = remainingCostBasis;
                        remainingGrams = 0m;
                        remainingCostBasis = 0m;
                    }
                    else
                    {
                        decimal currentAvgCost = remainingCostBasis / remainingGrams;
                        costBasisForDisposed = Math.Round(disposedGrams * currentAvgCost, 2);
                        remainingGrams -= disposedGrams;
                        remainingCostBasis -= costBasisForDisposed;
                        if (remainingGrams <= 0 || remainingCostBasis < 0)
                        {
                            remainingGrams = 0m;
                            remainingCostBasis = 0m;
                        }
                    }

                    decimal realizedPnL = -costBasisForDisposed;
                    result.TransactionCalculations[t.Id] = (costBasisForDisposed, realizedPnL);
                }
            }

            result.RemainingGrams = remainingGrams;
            result.RemainingCostBasis = remainingCostBasis;
            return result;
        }

        private static bool IsMetalAccount(string type) =>
            string.Equals(type, "gold", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(type, "silver", StringComparison.OrdinalIgnoreCase);

        private static bool IsAssetAccount(Account? account)
        {
            if (account == null) return false;
            if (IsMetalAccount(account.Type)) return false;
            if (!string.IsNullOrEmpty(account.PropertyCategory)) return true;
            if (account.Type == "investment") return true;
            return false;
        }

        private async Task EnrichPortfolioAccountDtoAsync(AccountDto dto, Account acc, List<PortfolioPosition> posList)
        {
            decimal convertedPosVal = 0m;
            var unconverted = new List<string>();
            bool hasUnpriced = false;
            foreach (var p in posList)
            {
                var nativeVal = ComputePositionNativeMarketValue(p);
                if (!nativeVal.HasValue)
                {
                    hasUnpriced = true;
                    continue;
                }
                var fx = await ResolveCurrencyPairRateAsync(p.Currency, acc.Currency);
                if (fx.HasValue && fx.Value > 0)
                {
                    convertedPosVal += Math.Round(nativeVal.Value * fx.Value, 2, MidpointRounding.AwayFromZero);
                }
                else if (!unconverted.Contains(p.Currency, StringComparer.OrdinalIgnoreCase))
                {
                    unconverted.Add(p.Currency.ToUpperInvariant());
                }
            }

            dto.PortfolioCashBalance = Math.Round(acc.Balance, 2);
            dto.PortfolioPositionsValue = Math.Round(convertedPosVal, 2);
            dto.PortfolioValuationStatus = (!hasUnpriced && unconverted.Count == 0) ? "complete" : "partial";
            dto.PortfolioUnconvertedCurrencies = unconverted;
            dto.Balance = Math.Round(acc.Balance + convertedPosVal, 2);
        }

        private static decimal? ComputePositionNativeMarketValue(PortfolioPosition p)
        {
            if (p.IsDeleted) return 0m;
            if (p.IsQuantityUnknown)
            {
                return p.ManualMarketValue.HasValue && p.ManualMarketValue.Value > 0
                    ? Math.Round(p.ManualMarketValue.Value, 2, MidpointRounding.AwayFromZero)
                    : null;
            }
            if (p.Quantity <= 0) return 0m;

            var marketUpdated = p.MarketPriceUpdatedAt ?? (p.CurrentPrice.HasValue && p.PriceStatus != "manual" ? p.PriceUpdatedAt : null);
            var manualUpdated = p.ManualValuationUpdatedAt ?? (p.PriceStatus == "manual" ? p.PriceUpdatedAt : null);

            if (p.CurrentPrice.HasValue && (!p.ManualUnitPrice.HasValue || (marketUpdated.HasValue && (!manualUpdated.HasValue || marketUpdated.Value >= manualUpdated.Value))))
            {
                return Math.Round(p.Quantity * p.CurrentPrice.Value, 2, MidpointRounding.AwayFromZero);
            }
            if (p.ManualUnitPrice.HasValue)
            {
                return Math.Round(p.Quantity * p.ManualUnitPrice.Value, 2, MidpointRounding.AwayFromZero);
            }
            if (p.ManualMarketValue.HasValue)
            {
                return Math.Round(p.ManualMarketValue.Value, 2, MidpointRounding.AwayFromZero);
            }
            if (p.HasKnownCostBasis && p.AverageCostPerUnit.HasValue)
            {
                return Math.Round(p.Quantity * p.AverageCostPerUnit.Value, 2, MidpointRounding.AwayFromZero);
            }
            return null;
        }

        private async Task<decimal?> ResolveCurrencyPairRateAsync(string? fromCurrency, string? toCurrency)
        {
            var from = string.IsNullOrWhiteSpace(fromCurrency) ? "EGP" : fromCurrency.Trim().ToUpperInvariant();
            var to = string.IsNullOrWhiteSpace(toCurrency) ? "EGP" : toCurrency.Trim().ToUpperInvariant();
            if (string.Equals(from, to, StringComparison.OrdinalIgnoreCase)) return 1.0m;

            if (_currencyRepo != null)
            {
                var currencies = await _currencyRepo.GetAllAsync(c => c.Code == from || c.Code == to);
                var fromEntity = currencies.FirstOrDefault(c => string.Equals(c.Code, from, StringComparison.OrdinalIgnoreCase));
                var toEntity = currencies.FirstOrDefault(c => string.Equals(c.Code, to, StringComparison.OrdinalIgnoreCase));

                decimal? fromToEgp = from == "EGP" ? 1.0m : (fromEntity?.ExchangeRateToEgp > 0 ? fromEntity.ExchangeRateToEgp : null);
                decimal? toToEgp = to == "EGP" ? 1.0m : (toEntity?.ExchangeRateToEgp > 0 ? toEntity.ExchangeRateToEgp : null);

                if (fromToEgp.HasValue && toToEgp.HasValue)
                {
                    return Math.Round(fromToEgp.Value / toToEgp.Value, 6, MidpointRounding.AwayFromZero);
                }
            }

            if (_metalsService != null)
            {
                var rate = await _metalsService.GetExchangeRateAsync(from, to);
                if (rate.HasValue && rate.Value > 0) return rate.Value;
            }

            return null;
        }

        private static bool IsFinancialAccount(Account? account)
        {
            if (account == null) return false;
            if (IsMetalAccount(account.Type)) return false;
            if (account.Type == "investment" || account.Type == "certificate" || account.Type == "portfolio") return false;
            if (!string.IsNullOrEmpty(account.PropertyCategory)) return false;
            return true;
        }

        private static AccountDto MapToDto(Account a)
        {
            return new AccountDto
            {
                Id = a.Id,
                Name = a.Name,
                Type = a.Type,
                Currency = a.Currency,
                Balance = a.Balance,
                InitialBalance = a.InitialBalance,
                InstitutionId = a.InstitutionId,
                InstitutionNameAr = a.Institution?.NameAr,
                InstitutionNameEn = a.Institution?.NameEn,
                InstitutionLogoUrl = a.Institution?.LogoUrl ?? a.Institution?.LogoAsset,
                AccountNumber = a.AccountNumber,
                IconCode = a.IconCode,
                IsMain = a.IsMain,
                ExcludeFromTotal = a.ExcludeFromTotal,
                NotificationMethod = a.NotificationMethod,
                CardNumbersJson = a.CardNumbersJson,
                ReceiveAtmWithdrawals = a.ReceiveAtmWithdrawals,
                CreditLimit = a.CreditLimit,
                BillingDay = a.BillingDay,
                DueDay = a.DueDay,
                MinPaymentPercentage = a.MinPaymentPercentage,
                CreditBalanceConfirmed = a.CreditBalanceConfirmed,
                DefaultPaymentAccountId = a.DefaultPaymentAccountId,
                EWalletProvider = a.EWalletProvider,
                AutoAddInstapayFee = a.AutoAddInstapayFee,
                MetalKarat = a.MetalKarat,
                MetalWeightGrams = a.MetalWeightGrams,
                MetalPurchasePricePerGram = a.MetalPurchasePricePerGram,
                MetalPurchaseDate = a.MetalPurchaseDate,
                AutoUpdateMetalPrice = a.AutoUpdateMetalPrice,
                UseManualSellingPrice = a.UseManualSellingPrice,
                ManualSellingPricePerGram = a.ManualSellingPricePerGram,
                MetalCurrentValue = a.Balance,
                PropertyCategory = a.PropertyCategory,
                InvestmentPlatform = a.InvestmentPlatform,
                TotalInvestedAmount = a.TotalInvestedAmount,
                PendingCapitalAdjustment = a.PendingCapitalAdjustment,
                PurchasePrice = a.PurchasePrice,
                HasExplicitPurchasePrice = a.HasExplicitPurchasePrice,
                PurchaseDate = a.PurchaseDate,
                LastValuationDate = a.LastValuationDate,
                AnnualYieldRate = a.AnnualYieldRate,
                AutoEstimateValue = a.AutoEstimateValue,
                EstimateRateYearly = a.EstimateRateYearly,
                EstimateDirection = a.EstimateDirection,
                ReminderFrequency = a.ReminderFrequency,
                TargetSavingsGoal = a.TargetSavingsGoal ??
                    (string.Equals(a.Type, "savings", StringComparison.OrdinalIgnoreCase) &&
                     decimal.TryParse(a.AccountNumber?.Replace(",", ""), out var legacyGoalTarget) &&
                     legacyGoalTarget > 0m
                        ? legacyGoalTarget
                        : (decimal?)null),
                Note = a.Note,
                CertificatePayoutFrequency = a.CertificatePayoutFrequency,
                CertificateDepositAccountId = a.CertificateDepositAccountId,
                CertificateAutoAddIncome = a.CertificateAutoAddIncome,
                CertificateSubscriptionActive = a.CertificateSubscriptionActive,
                CertificateNextPayoutDate = a.CertificateNextPayoutDate,
                CertificateMaturityDate = a.CertificateMaturityDate,
                CertificateMaturityAcknowledged = a.CertificateMaturityAcknowledged,
                Status = string.IsNullOrWhiteSpace(a.Status) ? "active" : a.Status,
                ArchivedAt = a.ArchivedAt,
                SoldDate = a.SoldDate,
                SoldPrice = a.SoldPrice,
                CreatedAt = a.CreatedAt
            };
        }

        private static (string? InstitutionId, string? EWalletProvider) NormalizeProviderFields(
            string? accountType,
            string? institutionId,
            string? eWalletProvider)
        {
            static string? Clean(string? value) =>
                string.IsNullOrWhiteSpace(value) ? null : value.Trim();

            institutionId = Clean(institutionId);
            eWalletProvider = Clean(eWalletProvider);

            var normType = accountType?.Trim().Replace("-", "").Replace("_", "").ToLowerInvariant();
            if (normType == "ewallet" || normType == "wallet")
            {
                return (null, eWalletProvider ?? institutionId);
            }

            return (institutionId, null);
        }
    }
}
