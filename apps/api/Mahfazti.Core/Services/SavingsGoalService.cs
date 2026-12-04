using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.DTOs.Goals;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Core.Services
{
    public class SavingsGoalService : ISavingsGoalService
    {
        private readonly IRepository<SavingsGoal> _goalRepo;
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<CertificateGoalLink> _goalLinkRepo;
        private readonly IRepository<GoldGoalLink>? _goldLinkRepo;
        private readonly IRepository<WalletTransaction>? _walletTxRepo;
        private readonly IRepository<SavingsGoalTransaction>? _goalTxRepo;
        private readonly IRepository<Category>? _categoryRepo;

        public SavingsGoalService(
            IRepository<SavingsGoal> goalRepo,
            IRepository<Account> accountRepo,
            IRepository<CertificateGoalLink> goalLinkRepo,
            IRepository<GoldGoalLink>? goldLinkRepo = null,
            IRepository<WalletTransaction>? walletTxRepo = null,
            IRepository<SavingsGoalTransaction>? goalTxRepo = null,
            IRepository<Category>? categoryRepo = null)
        {
            _goalRepo = goalRepo;
            _accountRepo = accountRepo;
            _goalLinkRepo = goalLinkRepo;
            _goldLinkRepo = goldLinkRepo;
            _walletTxRepo = walletTxRepo;
            _goalTxRepo = goalTxRepo;
            _categoryRepo = categoryRepo;
        }

        public async Task EnsureLegacySavingsGoalsSyncedAsync(string userId)
        {
            var legacySavingsAccounts = await _accountRepo.GetAllAsync(
                a => a.UserId == userId && !a.IsDeleted && a.Type == "savings",
                isTracking: false);
            if (legacySavingsAccounts.Count == 0) return;

            var existingGoals = await _goalRepo.GetAllAsync(
                g => g.UserId == userId && g.LegacySavingsAccountId != null,
                isTracking: false);
            var goalsByLegacyAccId = existingGoals
                .Where(g => g.LegacySavingsAccountId.HasValue)
                .ToDictionary(g => g.LegacySavingsAccountId!.Value);

            bool createdAnyGoal = false;
            foreach (var acc in legacySavingsAccounts)
            {
                if (goalsByLegacyAccId.ContainsKey(acc.Id)) continue;

                decimal target = acc.TargetSavingsGoal ?? 0m;
                if (target <= 0m &&
                    decimal.TryParse(acc.AccountNumber?.Replace(",", ""), out var legacyNum) &&
                    legacyNum > 0m)
                {
                    target = legacyNum;
                }

                var newGoal = new SavingsGoal
                {
                    UserId = userId,
                    Name = acc.Name,
                    Currency = string.IsNullOrWhiteSpace(acc.Currency) ? "EGP" : acc.Currency.Trim().ToUpperInvariant(),
                    TargetAmount = target,
                    ContributedAmount = 0m,
                    LegacySavingsAccountId = acc.Id,
                    CreatedAt = acc.CreatedAt
                };
                await _goalRepo.CreateAsync(newGoal);
                createdAnyGoal = true;
            }
            if (createdAnyGoal)
            {
                await _goalRepo.SaveAsync();
                existingGoals = await _goalRepo.GetAllAsync(
                    g => g.UserId == userId && g.LegacySavingsAccountId != null,
                    isTracking: false);
                goalsByLegacyAccId = existingGoals
                    .Where(g => g.LegacySavingsAccountId.HasValue)
                    .ToDictionary(g => g.LegacySavingsAccountId!.Value);
            }

            var legacyLinks = await _goalLinkRepo.GetAllAsync(
                l => l.UserId == userId && l.SavingsGoalId == null && l.GoalAccountId != null,
                isTracking: true);

            bool updatedLinks = false;
            foreach (var link in legacyLinks)
            {
                if (link.GoalAccountId.HasValue &&
                    goalsByLegacyAccId.TryGetValue(link.GoalAccountId.Value, out var matchedGoal) &&
                    !matchedGoal.IsDeleted)
                {
                    link.SavingsGoalId = matchedGoal.Id;
                    await _goalLinkRepo.UpdateAsync(link);
                    updatedLinks = true;
                }
            }
            if (updatedLinks)
            {
                await _goalLinkRepo.SaveAsync();
            }
        }

        public async Task<List<SavingsGoalDto>> GetGoalsAsync(string userId)
        {
            await EnsureLegacySavingsGoalsSyncedAsync(userId);

            var goals = await _goalRepo.GetAllAsync(
                g => g.UserId == userId && !g.IsDeleted,
                orderBy: q => q.OrderBy(g => g.CreatedAt).ThenBy(g => g.Id),
                isTracking: false);

            if (goals.Count == 0) return new List<SavingsGoalDto>();

            var accounts = await _accountRepo.GetAllAsync(
                a => a.UserId == userId && !a.IsDeleted &&
                     (a.Type == "savings" || a.Type == "certificate" || a.Type == "gold") &&
                     (string.IsNullOrWhiteSpace(a.Status) || a.Status == "active" ||
                      (a.Type == "certificate" && a.Status == "matured")),
                isTracking: false);

            var accountsById = accounts.ToDictionary(a => a.Id);
            var goalsById = goals.ToDictionary(g => g.Id);

            var links = await _goalLinkRepo.GetAllAsync(l => l.UserId == userId, isTracking: false);

            // Resolve each link to its SavingsGoalId
            var goalsByLegacyId = goals
                .Where(g => g.LegacySavingsAccountId.HasValue)
                .ToDictionary(g => g.LegacySavingsAccountId!.Value, g => g.Id);

            var resolvedLinks = new List<(int CertId, int GoalId)>();
            foreach (var link in links)
            {
                int? resolvedGoalId = link.SavingsGoalId;
                if (!resolvedGoalId.HasValue && link.GoalAccountId.HasValue &&
                    goalsByLegacyId.TryGetValue(link.GoalAccountId.Value, out var mappedId))
                {
                    resolvedGoalId = mappedId;
                }
                if (!resolvedGoalId.HasValue) continue;
                if (!goalsById.TryGetValue(resolvedGoalId.Value, out var g)) continue;
                if (!accountsById.TryGetValue(link.CertificateAccountId, out var c)) continue;
                if (!string.Equals(c.Type, "certificate", StringComparison.OrdinalIgnoreCase)) continue;
                if (!string.Equals(c.Currency, g.Currency, StringComparison.OrdinalIgnoreCase)) continue;
                resolvedLinks.Add((c.Id, g.Id));
            }

            var distinctLinks = resolvedLinks.Distinct().ToList();
            var goalIdsByCert = distinctLinks
                .GroupBy(x => x.CertId)
                .ToDictionary(grp => grp.Key, grp => grp.Select(x => x.GoalId).OrderBy(id => id).ToList());

            var linkedCertsByGoal = new Dictionary<int, List<GoalLinkedCertificateDto>>();
            var todayUtc = DateTime.UtcNow.Date;

            foreach (var kv in goalIdsByCert)
            {
                var certAcc = accountsById[kv.Key];
                var orderedGoalIds = kv.Value;
                var distribution = CertificateAllocationHelper.DistributePrincipalAcrossGoals(
                    certAcc.Balance,
                    certAcc.Currency,
                    orderedGoalIds);
                var isMatured = string.Equals(certAcc.Status, "matured", StringComparison.OrdinalIgnoreCase) ||
                    (certAcc.CertificateMaturityDate.HasValue && certAcc.CertificateMaturityDate.Value.Date <= todayUtc);

                foreach (var gId in orderedGoalIds)
                {
                    var share = distribution.GetValueOrDefault(gId, 0m);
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
                        SharedAcrossGoalsCount = orderedGoalIds.Count,
                        IsMatured = isMatured
                    });
                }
            }

            var linkedGoldByGoal = new Dictionary<int, List<GoalLinkedGoldDto>>();
            if (_goldLinkRepo != null)
            {
                var goldLinks = await _goldLinkRepo.GetAllAsync(l => l.UserId == userId, isTracking: false);
                var validGoldLinks = new List<(int GoldId, int GoalId)>();
                foreach (var gl in goldLinks)
                {
                    if (!goalsById.TryGetValue(gl.SavingsGoalId, out var g)) continue;
                    if (!accountsById.TryGetValue(gl.GoldAccountId, out var goldAcc)) continue;
                    if (!string.Equals(goldAcc.Type, "gold", StringComparison.OrdinalIgnoreCase)) continue;
                    if (!string.Equals(goldAcc.Currency, g.Currency, StringComparison.OrdinalIgnoreCase)) continue;
                    validGoldLinks.Add((goldAcc.Id, g.Id));
                }

                var goalIdsByGold = validGoldLinks
                    .Distinct()
                    .GroupBy(x => x.GoldId)
                    .ToDictionary(grp => grp.Key, grp => grp.Select(x => x.GoalId).OrderBy(id => id).ToList());

                foreach (var kv in goalIdsByGold)
                {
                    var goldAcc = accountsById[kv.Key];
                    var orderedGoalIds = kv.Value;
                    var distribution = CertificateAllocationHelper.DistributePrincipalAcrossGoals(
                        goldAcc.Balance,
                        goldAcc.Currency,
                        orderedGoalIds);

                    foreach (var gId in orderedGoalIds)
                    {
                        var share = distribution.GetValueOrDefault(gId, 0m);
                        if (!linkedGoldByGoal.TryGetValue(gId, out var gList))
                        {
                            gList = new List<GoalLinkedGoldDto>();
                            linkedGoldByGoal[gId] = gList;
                        }
                        gList.Add(new GoalLinkedGoldDto
                        {
                            GoldAccountId = goldAcc.Id,
                            GoldAccountName = goldAcc.Name,
                            Currency = goldAcc.Currency,
                            MetalKarat = goldAcc.MetalKarat,
                            MetalWeightGrams = goldAcc.MetalWeightGrams,
                            GoldCurrentValue = goldAcc.Balance,
                            EffectiveContribution = share,
                            SharedAcrossGoalsCount = orderedGoalIds.Count
                        });
                    }
                }
            }

            return goals.Select(g =>
            {
                decimal legacyBal = 0m;
                if (g.LegacySavingsAccountId.HasValue &&
                    accountsById.TryGetValue(g.LegacySavingsAccountId.Value, out var legacyAcc))
                {
                    legacyBal = legacyAcc.Balance;
                }
                var totalContributed = Math.Round(g.ContributedAmount + legacyBal, 2, MidpointRounding.AwayFromZero);
                var certs = linkedCertsByGoal.GetValueOrDefault(g.Id) ?? new List<GoalLinkedCertificateDto>();
                var linkedTotal = Math.Round(certs.Sum(c => c.EffectiveContribution), 2, MidpointRounding.AwayFromZero);
                var golds = linkedGoldByGoal.GetValueOrDefault(g.Id) ?? new List<GoalLinkedGoldDto>();
                var linkedGoldTotal = Math.Round(golds.Sum(x => x.EffectiveContribution), 2, MidpointRounding.AwayFromZero);

                return new SavingsGoalDto
                {
                    Id = g.Id,
                    Name = g.Name,
                    Currency = g.Currency,
                    TargetAmount = g.TargetAmount,
                    ContributedAmount = g.ContributedAmount,
                    LegacyAccountBalance = legacyBal,
                    TotalContributedAmount = totalContributed,
                    LinkedCertificatesBalance = linkedTotal,
                    LinkedGoldBalance = linkedGoldTotal,
                    TotalProgressAmount = Math.Round(totalContributed + linkedTotal + linkedGoldTotal, 2, MidpointRounding.AwayFromZero),
                    LegacySavingsAccountId = g.LegacySavingsAccountId,
                    TargetDate = g.TargetDate,
                    CreatedAt = g.CreatedAt,
                    LinkedCertificates = certs,
                    LinkedGoldAccounts = golds
                };
            }).ToList();
        }

        public async Task<SavingsGoalDto> GetGoalByIdAsync(string userId, int goalId)
        {
            var goals = await GetGoalsAsync(userId);
            return goals.FirstOrDefault(g => g.Id == goalId)
                ?? throw new KeyNotFoundException("Savings goal was not found.");
        }

        public async Task<SavingsGoalDto> CreateGoalAsync(string userId, CreateSavingsGoalDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.Name))
                throw new ArgumentException("Goal name is required.");
            if (dto.TargetAmount < 0m)
                throw new ArgumentException("Target amount cannot be negative.");
            if (dto.InitialContributedAmount < 0m)
                throw new ArgumentException("Initial contributed amount cannot be negative.");

            var roundedInitial = Math.Round(dto.InitialContributedAmount, 2, MidpointRounding.AwayFromZero);
            var fundingSource = (dto.FundingSource ?? "none").Trim().ToLowerInvariant();
            if (roundedInitial > 0m && (fundingSource == "from_account" || dto.SourceAccountId.HasValue))
            {
                if (!dto.SourceAccountId.HasValue)
                    throw new ArgumentException("Source account is required when funding from an account.");

                var dbTx = await _accountRepo.BeginTransactionAsync();
                try
                {
                    var goal = new SavingsGoal
                    {
                        UserId = userId,
                        Name = dto.Name.Trim(),
                        Currency = string.IsNullOrWhiteSpace(dto.Currency) ? "EGP" : dto.Currency.Trim().ToUpperInvariant(),
                        TargetAmount = Math.Round(dto.TargetAmount, 2, MidpointRounding.AwayFromZero),
                        ContributedAmount = 0m,
                        TargetDate = dto.TargetDate.HasValue ? DateTime.SpecifyKind(dto.TargetDate.Value.Date, DateTimeKind.Utc) : null,
                        CreatedAt = DateTime.UtcNow
                    };
                    await _goalRepo.CreateAsync(goal);
                    await _goalRepo.SaveAsync();

                    await TopUpGoalInternalAsync(userId, goal, new TopUpGoalDto
                    {
                        Amount = roundedInitial,
                        SourceAccountId = dto.SourceAccountId,
                        ExchangeRate = dto.ExchangeRate,
                        IsExternalInitial = false,
                        Note = "Initial contribution",
                        IdempotencyKey = dto.IdempotencyKey
                    });

                    var created = await GetGoalByIdAsync(userId, goal.Id);
                    if (dbTx != null) await _accountRepo.CommitTransactionAsync();
                    return created;
                }
                catch
                {
                    if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                    throw;
                }
                finally
                {
                    if (dbTx != null) await dbTx.DisposeAsync();
                }
            }

            var newGoal = new SavingsGoal
            {
                UserId = userId,
                Name = dto.Name.Trim(),
                Currency = string.IsNullOrWhiteSpace(dto.Currency) ? "EGP" : dto.Currency.Trim().ToUpperInvariant(),
                TargetAmount = Math.Round(dto.TargetAmount, 2, MidpointRounding.AwayFromZero),
                ContributedAmount = roundedInitial,
                TargetDate = dto.TargetDate.HasValue ? DateTime.SpecifyKind(dto.TargetDate.Value.Date, DateTimeKind.Utc) : null,
                CreatedAt = DateTime.UtcNow
            };

            await _goalRepo.CreateAsync(newGoal);
            await _goalRepo.SaveAsync();

            if (roundedInitial > 0m && _goalTxRepo != null)
            {
                await _goalTxRepo.CreateAsync(new SavingsGoalTransaction
                {
                    UserId = userId,
                    SavingsGoalId = newGoal.Id,
                    Type = "external_initial",
                    Amount = roundedInitial,
                    Currency = newGoal.Currency,
                    ExchangeRate = 1.0m,
                    Date = DateTime.UtcNow,
                    Note = "Initial external balance",
                    IdempotencyKey = string.IsNullOrWhiteSpace(dto.IdempotencyKey) ? null : dto.IdempotencyKey.Trim(),
                    CreatedAt = DateTime.UtcNow
                });
                await _goalTxRepo.SaveAsync();
            }

            return await GetGoalByIdAsync(userId, newGoal.Id);
        }

        public async Task<SavingsGoalDto> UpdateGoalAsync(string userId, int goalId, UpdateSavingsGoalDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.Name))
                throw new ArgumentException("Goal name is required.");
            if (dto.TargetAmount < 0m)
                throw new ArgumentException("Target amount cannot be negative.");
            if (dto.ContributedAmount.HasValue)
                throw new InvalidOperationException("Direct balance edits are not allowed. Use top-up, withdraw, or spend.");

            var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: true)
                ?? throw new KeyNotFoundException("Savings goal was not found.");

            goal.Name = dto.Name.Trim();
            goal.TargetAmount = Math.Round(dto.TargetAmount, 2, MidpointRounding.AwayFromZero);
            if (dto.ClearTargetDate)
                goal.TargetDate = null;
            else if (dto.TargetDate.HasValue)
                goal.TargetDate = DateTime.SpecifyKind(dto.TargetDate.Value.Date, DateTimeKind.Utc);
            goal.UpdatedAt = DateTime.UtcNow;

            await _goalRepo.UpdateAsync(goal);
            await _goalRepo.SaveAsync();

            if (goal.LegacySavingsAccountId.HasValue)
            {
                var legacyAcc = await _accountRepo.GetAsync(
                    a => a.Id == goal.LegacySavingsAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: true);
                if (legacyAcc != null)
                {
                    legacyAcc.Name = goal.Name;
                    legacyAcc.TargetSavingsGoal = goal.TargetAmount;
                    legacyAcc.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(legacyAcc);
                    await _accountRepo.SaveAsync();
                }
            }

            return await GetGoalByIdAsync(userId, goal.Id);
        }

        public async Task<List<SavingsGoalTransactionDto>> GetGoalTransactionsAsync(string userId, int goalId)
        {
            var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: false)
                ?? throw new KeyNotFoundException("Savings goal was not found.");

            var txs = _goalTxRepo != null
                ? await _goalTxRepo.GetAllAsync(
                    t => t.UserId == userId && t.SavingsGoalId == goal.Id && !t.IsDeleted,
                    orderBy: q => q.OrderByDescending(t => t.Date).ThenByDescending(t => t.Id),
                    isTracking: false)
                : new List<SavingsGoalTransaction>();

            var linkedWalletTxIds = txs
                .Where(t => t.WalletTransactionId.HasValue)
                .Select(t => t.WalletTransactionId!.Value)
                .Concat(txs.Where(t => t.SecondaryWalletTransactionId.HasValue)
                    .Select(t => t.SecondaryWalletTransactionId!.Value))
                .ToHashSet();

            var legacyWalletTxs = new List<WalletTransaction>();
            if (goal.LegacySavingsAccountId.HasValue && _walletTxRepo != null)
            {
                var legacyId = goal.LegacySavingsAccountId.Value;
                var rawLegacy = await _walletTxRepo.GetAllAsync(
                    w => w.UserId == userId && !w.IsDeleted &&
                         (w.AccountId == legacyId || w.ToAccountId == legacyId),
                    orderBy: q => q.OrderByDescending(w => w.TransactionDate).ThenByDescending(w => w.Id),
                    isTracking: false);
                var goalTagPrefix = $"goal:{goal.Id};";
                legacyWalletTxs = rawLegacy
                    .Where(w => !linkedWalletTxIds.Contains(w.Id) &&
                                (w.Tags == null || !w.Tags.Contains(goalTagPrefix, StringComparison.OrdinalIgnoreCase)))
                    .ToList();
            }

            var accountIds = txs
                .Where(t => t.SourceAccountId.HasValue)
                .Select(t => t.SourceAccountId!.Value)
                .Concat(legacyWalletTxs.Where(w => w.AccountId.HasValue).Select(w => w.AccountId!.Value))
                .Concat(legacyWalletTxs.Where(w => w.ToAccountId.HasValue).Select(w => w.ToAccountId!.Value))
                .Distinct()
                .ToList();

            var accountsMap = new Dictionary<int, Account>();
            if (accountIds.Count > 0)
            {
                var accs = await _accountRepo.GetAllAsync(
                    a => a.UserId == userId && accountIds.Contains(a.Id),
                    isTracking: false);
                accountsMap = accs.ToDictionary(a => a.Id);
            }

            var categoryIds = txs
                .Where(t => t.CategoryId.HasValue)
                .Select(t => t.CategoryId!.Value)
                .Concat(legacyWalletTxs.Where(w => w.CategoryId.HasValue).Select(w => w.CategoryId!.Value))
                .Distinct()
                .ToList();

            var categoriesMap = new Dictionary<int, Category>();
            if (categoryIds.Count > 0 && _categoryRepo != null)
            {
                var cats = await _categoryRepo.GetAllAsync(
                    c => categoryIds.Contains(c.Id),
                    isTracking: false);
                categoriesMap = cats.ToDictionary(c => c.Id);
            }

            var combined = new List<SavingsGoalTransactionDto>(txs.Count + legacyWalletTxs.Count);

            foreach (var t in txs)
            {
                accountsMap.TryGetValue(t.SourceAccountId ?? -1, out var acc);
                Category? cat = null;
                if (t.CategoryId.HasValue)
                    categoriesMap.TryGetValue(t.CategoryId.Value, out cat);
                combined.Add(new SavingsGoalTransactionDto
                {
                    Id = t.Id,
                    SavingsGoalId = t.SavingsGoalId,
                    Type = t.Type,
                    SourceKind = "goal_ledger",
                    IsReversible = !string.Equals(t.Type, "adjustment", StringComparison.OrdinalIgnoreCase),
                    Amount = t.Amount,
                    Currency = t.Currency,
                    SourceAccountId = t.SourceAccountId,
                    SourceAccountName = acc?.Name,
                    SourceAmount = t.SourceAmount,
                    SourceCurrency = t.SourceCurrency,
                    ExchangeRate = t.ExchangeRate,
                    CategoryId = t.CategoryId,
                    CategoryNameAr = cat?.NameAr,
                    CategoryNameEn = cat?.NameEn,
                    WalletTransactionId = t.WalletTransactionId,
                    Date = t.Date,
                    Note = t.Note,
                    CreatedAt = t.CreatedAt
                });
            }

            if (goal.LegacySavingsAccountId.HasValue)
            {
                var legacyId = goal.LegacySavingsAccountId.Value;
                foreach (var w in legacyWalletTxs)
                {
                    var txTypeLower = (w.Type ?? string.Empty).ToLowerInvariant();
                    var isIncoming = txTypeLower is "deposit" or "income" ||
                        (txTypeLower == "transfer" && w.ToAccountId == legacyId && w.AccountId != legacyId);
                    var displayAmount = isIncoming && w.ToAccountId == legacyId && w.DestinationAmount.HasValue
                        ? w.DestinationAmount.Value
                        : w.Amount;

                    int? counterpartyId = isIncoming ? w.AccountId : w.ToAccountId;
                    Account? counterparty = null;
                    if (counterpartyId.HasValue)
                        accountsMap.TryGetValue(counterpartyId.Value, out counterparty);

                    Category? cat = null;
                    if (w.CategoryId.HasValue)
                        categoriesMap.TryGetValue(w.CategoryId.Value, out cat);

                    var noteParts = new List<string>();
                    if (!string.IsNullOrWhiteSpace(w.Title)) noteParts.Add(w.Title.Trim());
                    if (!string.IsNullOrWhiteSpace(w.Description) &&
                        !string.Equals(w.Description.Trim(), w.Title?.Trim(), StringComparison.OrdinalIgnoreCase))
                    {
                        noteParts.Add(w.Description.Trim());
                    }

                    combined.Add(new SavingsGoalTransactionDto
                    {
                        Id = -w.Id, // Negative synthetic ID so it never collides with SavingsGoalTransaction.Id
                        SavingsGoalId = goal.Id,
                        Type = isIncoming ? "legacy_in" : "legacy_out",
                        SourceKind = "legacy_account",
                        IsReversible = false,
                        Amount = displayAmount,
                        Currency = goal.Currency,
                        SourceAccountId = counterpartyId,
                        SourceAccountName = counterparty?.Name,
                        SourceAmount = w.Amount,
                        SourceCurrency = w.Currency,
                        ExchangeRate = w.ExchangeRate,
                        CategoryId = w.CategoryId,
                        CategoryNameAr = cat?.NameAr,
                        CategoryNameEn = cat?.NameEn,
                        WalletTransactionId = w.Id,
                        Date = w.TransactionDate,
                        Note = noteParts.Count > 0 ? string.Join(" — ", noteParts) : null,
                        CreatedAt = w.CreatedAt
                    });
                }
            }

            return combined
                .OrderByDescending(x => x.Date)
                .ThenByDescending(x => x.CreatedAt)
                .ToList();
        }

        public Task<SavingsGoalDto> AddContributionAsync(string userId, int goalId, AddGoalContributionDto dto)
        {
            if (dto.Amount == 0m)
                throw new ArgumentException("Contribution amount cannot be zero.");

            if (dto.Amount > 0m)
            {
                return TopUpGoalAsync(userId, goalId, new TopUpGoalDto
                {
                    Amount = dto.Amount,
                    SourceAccountId = dto.SourceAccountId,
                    ExchangeRate = dto.ExchangeRate,
                    IsExternalInitial = dto.IsExternalInitial || !dto.SourceAccountId.HasValue,
                    Date = dto.Date,
                    Note = dto.Note,
                    IdempotencyKey = dto.IdempotencyKey
                });
            }

            if (!dto.SourceAccountId.HasValue)
                throw new ArgumentException("Negative contributions require a destination liquid account, or use the spend endpoint.");

            return WithdrawFromGoalAsync(userId, goalId, new WithdrawGoalDto
            {
                Amount = Math.Abs(dto.Amount),
                DestinationAccountId = dto.SourceAccountId.Value,
                ExchangeRate = dto.ExchangeRate,
                Date = dto.Date,
                Note = dto.Note,
                IdempotencyKey = dto.IdempotencyKey
            });
        }

        public async Task<SavingsGoalDto> TopUpGoalAsync(string userId, int goalId, TopUpGoalDto dto)
        {
            var goalAmount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
            if (goalAmount <= 0m)
                throw new ArgumentException("Top-up amount must be greater than zero.");
            if (!dto.IsExternalInitial && !dto.SourceAccountId.HasValue)
                throw new ArgumentException("Source account is required when adding money from an account.");
            if (dto.SourceAccountId.HasValue && _walletTxRepo == null)
                throw new InvalidOperationException("Wallet transaction repository is required for funded contributions.");

            var idempotencyKey = string.IsNullOrWhiteSpace(dto.IdempotencyKey) ? null : dto.IdempotencyKey.Trim();
            var expectedType = dto.IsExternalInitial && !dto.SourceAccountId.HasValue ? "external_initial" : "top_up";

            if (idempotencyKey != null && _goalTxRepo != null)
            {
                var existing = await _goalTxRepo.GetAsync(
                    t => t.UserId == userId && t.SavingsGoalId == goalId && t.IdempotencyKey == idempotencyKey && !t.IsDeleted,
                    isTracking: false);
                if (existing != null)
                {
                    if (!string.Equals(existing.Type, expectedType, StringComparison.OrdinalIgnoreCase) ||
                        existing.Amount != goalAmount ||
                        existing.SourceAccountId != dto.SourceAccountId)
                    {
                        throw new InvalidOperationException("Idempotency key conflict: request parameters do not match the original operation.");
                    }
                    return await GetGoalByIdAsync(userId, goalId);
                }
            }

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: true)
                    ?? throw new KeyNotFoundException("Savings goal was not found.");

                await TopUpGoalInternalAsync(userId, goal, dto);

                var updatedGoal = await GetGoalByIdAsync(userId, goalId);
                if (dbTx != null) await _accountRepo.CommitTransactionAsync();
                return updatedGoal;
            }
            catch (Exception ex) when (idempotencyKey != null && _goalTxRepo != null && IsUniqueConstraintViolation(ex))
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                var existing = await _goalTxRepo.GetAsync(
                    t => t.UserId == userId && t.SavingsGoalId == goalId && t.IdempotencyKey == idempotencyKey && !t.IsDeleted,
                    isTracking: false);
                if (existing != null)
                {
                    if (!string.Equals(existing.Type, expectedType, StringComparison.OrdinalIgnoreCase) ||
                        existing.Amount != goalAmount ||
                        existing.SourceAccountId != dto.SourceAccountId)
                    {
                        throw new InvalidOperationException("Idempotency key conflict: request parameters do not match the original operation.");
                    }
                    return await GetGoalByIdAsync(userId, goalId);
                }
                throw;
            }
            catch
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                throw;
            }
            finally
            {
                if (dbTx != null) await dbTx.DisposeAsync();
            }
        }

        private async Task TopUpGoalInternalAsync(string userId, SavingsGoal goal, TopUpGoalDto dto)
        {
            var goalAmount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
            var effectiveDate = dto.Date.HasValue ? DateTime.SpecifyKind(dto.Date.Value, DateTimeKind.Utc) : DateTime.UtcNow;
            var idempotencyKey = string.IsNullOrWhiteSpace(dto.IdempotencyKey) ? null : dto.IdempotencyKey.Trim();
            int? walletTxId = null;
            int? sourceAccountId = null;
            decimal? sourceAmount = null;
            string? sourceCurrency = null;
            decimal effectiveRate = 1.0m;
            var txType = "external_initial";

            if (dto.SourceAccountId.HasValue)
            {
                txType = "top_up";
                var sourceAcc = await _accountRepo.GetAsync(
                    a => a.Id == dto.SourceAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: true)
                    ?? throw new KeyNotFoundException("Source account was not found.");

                var sourceType = (sourceAcc.Type ?? string.Empty).ToLowerInvariant();
                if (sourceType is not ("cash" or "bank" or "ewallet"))
                    throw new InvalidOperationException("Source account must be a liquid account (cash, bank, or e-wallet).");

                decimal debitAmount;
                if (string.Equals(sourceAcc.Currency, goal.Currency, StringComparison.OrdinalIgnoreCase))
                {
                    debitAmount = goalAmount;
                }
                else
                {
                    if (!dto.ExchangeRate.HasValue || dto.ExchangeRate.Value <= 0m)
                        throw new ArgumentException("Exchange rate is required when source account currency differs from goal currency.");
                    effectiveRate = dto.ExchangeRate.Value;
                    debitAmount = Math.Round(goalAmount * effectiveRate, 2, MidpointRounding.AwayFromZero);
                    if (debitAmount <= 0m)
                        throw new ArgumentException("Converted debit amount is too small to process.");
                }

                if (sourceAcc.Balance < debitAmount)
                    throw new InvalidOperationException($"Insufficient balance in {sourceAcc.Name} ({sourceAcc.Balance:0.##} {sourceAcc.Currency}).");

                sourceAcc.Balance = Math.Round(sourceAcc.Balance - debitAmount, 2, MidpointRounding.AwayFromZero);
                sourceAcc.UpdatedAt = DateTime.UtcNow;
                await _accountRepo.UpdateAsync(sourceAcc);
                await _accountRepo.SaveAsync();

                var walletTx = new WalletTransaction
                {
                    UserId = userId,
                    AccountId = sourceAcc.Id,
                    Amount = debitAmount,
                    Currency = sourceAcc.Currency,
                    ExchangeRate = effectiveRate,
                    DestinationAmount = goalAmount,
                    Type = "Transfer",
                    Title = string.IsNullOrWhiteSpace(dto.Note) ? $"Goal: {goal.Name}" : dto.Note.Trim(),
                    Description = $"Earmarked to savings goal {goal.Name}",
                    Tags = $"goal:{goal.Id};goal_top_up",
                    TransactionDate = effectiveDate,
                    CreatedAt = DateTime.UtcNow
                };
                await _walletTxRepo!.CreateAsync(walletTx);
                await _walletTxRepo.SaveAsync();

                walletTxId = walletTx.Id;
                sourceAccountId = sourceAcc.Id;
                sourceAmount = debitAmount;
                sourceCurrency = sourceAcc.Currency;
            }

            goal.ContributedAmount = Math.Round(goal.ContributedAmount + goalAmount, 2, MidpointRounding.AwayFromZero);
            goal.UpdatedAt = DateTime.UtcNow;
            await _goalRepo.UpdateAsync(goal);
            await _goalRepo.SaveAsync();

            if (_goalTxRepo != null)
            {
                await _goalTxRepo.CreateAsync(new SavingsGoalTransaction
                {
                    UserId = userId,
                    SavingsGoalId = goal.Id,
                    Type = txType,
                    Amount = goalAmount,
                    Currency = goal.Currency,
                    SourceAccountId = sourceAccountId,
                    SourceAmount = sourceAmount,
                    SourceCurrency = sourceCurrency,
                    ExchangeRate = effectiveRate,
                    WalletTransactionId = walletTxId,
                    Date = effectiveDate,
                    Note = string.IsNullOrWhiteSpace(dto.Note) ? null : dto.Note.Trim(),
                    IdempotencyKey = idempotencyKey,
                    CreatedAt = DateTime.UtcNow
                });
                await _goalTxRepo.SaveAsync();
            }
        }

        public async Task<SavingsGoalDto> WithdrawFromGoalAsync(string userId, int goalId, WithdrawGoalDto dto)
        {
            var goalAmount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
            if (goalAmount <= 0m)
                throw new ArgumentException("Withdrawal amount must be greater than zero.");
            if (dto.DestinationAccountId <= 0)
                throw new ArgumentException("Destination liquid account is required.");
            if (_walletTxRepo == null)
                throw new InvalidOperationException("Wallet transaction repository is required for withdrawals.");

            var idempotencyKey = string.IsNullOrWhiteSpace(dto.IdempotencyKey) ? null : dto.IdempotencyKey.Trim();
            if (idempotencyKey != null && _goalTxRepo != null)
            {
                var existing = await _goalTxRepo.GetAsync(
                    t => t.UserId == userId && t.SavingsGoalId == goalId && t.IdempotencyKey == idempotencyKey && !t.IsDeleted,
                    isTracking: false);
                if (existing != null)
                {
                    if (!string.Equals(existing.Type, "withdraw", StringComparison.OrdinalIgnoreCase) ||
                        existing.Amount != goalAmount ||
                        existing.SourceAccountId != dto.DestinationAccountId)
                    {
                        throw new InvalidOperationException("Idempotency key conflict: request parameters do not match the original operation.");
                    }
                    return await GetGoalByIdAsync(userId, goalId);
                }
            }

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: true)
                    ?? throw new KeyNotFoundException("Savings goal was not found.");

                await WithdrawGoalInternalAsync(userId, goal, dto);

                var updatedGoal = await GetGoalByIdAsync(userId, goalId);
                if (dbTx != null) await _accountRepo.CommitTransactionAsync();
                return updatedGoal;
            }
            catch (Exception ex) when (idempotencyKey != null && _goalTxRepo != null && IsUniqueConstraintViolation(ex))
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                var existing = await _goalTxRepo.GetAsync(
                    t => t.UserId == userId && t.SavingsGoalId == goalId && t.IdempotencyKey == idempotencyKey && !t.IsDeleted,
                    isTracking: false);
                if (existing != null)
                {
                    if (!string.Equals(existing.Type, "withdraw", StringComparison.OrdinalIgnoreCase) ||
                        existing.Amount != goalAmount ||
                        existing.SourceAccountId != dto.DestinationAccountId)
                    {
                        throw new InvalidOperationException("Idempotency key conflict: request parameters do not match the original operation.");
                    }
                    return await GetGoalByIdAsync(userId, goalId);
                }
                throw;
            }
            catch
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                throw;
            }
            finally
            {
                if (dbTx != null) await dbTx.DisposeAsync();
            }
        }

        private async Task WithdrawGoalInternalAsync(string userId, SavingsGoal goal, WithdrawGoalDto dto)
        {
            var goalAmount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);

            Account? legacyAcc = null;
            if (goal.LegacySavingsAccountId.HasValue)
            {
                legacyAcc = await _accountRepo.GetAsync(
                    a => a.Id == goal.LegacySavingsAccountId.Value && a.UserId == userId && !a.IsDeleted,
                    isTracking: true);
            }

            var totalDirectCash = Math.Round(goal.ContributedAmount + (legacyAcc?.Balance ?? 0m), 2, MidpointRounding.AwayFromZero);
            if (goalAmount > totalDirectCash)
                throw new InvalidOperationException("Withdrawal exceeds direct goal cash contributions. Linked gold and certificates cannot be withdrawn from a goal.");

            var destAcc = await _accountRepo.GetAsync(
                a => a.Id == dto.DestinationAccountId && a.UserId == userId && !a.IsDeleted,
                isTracking: true)
                ?? throw new KeyNotFoundException("Destination account was not found.");

            var destType = (destAcc.Type ?? string.Empty).ToLowerInvariant();
            if (destType is not ("cash" or "bank" or "ewallet"))
                throw new InvalidOperationException("Destination account must be a liquid account (cash, bank, or e-wallet).");

            decimal creditAmount;
            decimal effectiveRate = 1.0m;
            if (string.Equals(destAcc.Currency, goal.Currency, StringComparison.OrdinalIgnoreCase))
            {
                creditAmount = goalAmount;
            }
            else
            {
                if (!dto.ExchangeRate.HasValue || dto.ExchangeRate.Value <= 0m)
                    throw new ArgumentException("Exchange rate is required when destination account currency differs from goal currency.");
                effectiveRate = dto.ExchangeRate.Value;
                creditAmount = Math.Round(goalAmount * effectiveRate, 2, MidpointRounding.AwayFromZero);
                if (creditAmount <= 0m)
                    throw new ArgumentException("Converted credit amount is too small to process.");
            }

            var effectiveDate = dto.Date.HasValue ? DateTime.SpecifyKind(dto.Date.Value, DateTimeKind.Utc) : DateTime.UtcNow;
            var idempotencyKey = string.IsNullOrWhiteSpace(dto.IdempotencyKey) ? null : dto.IdempotencyKey.Trim();

            var fromNew = Math.Min(goal.ContributedAmount, goalAmount);
            var fromLegacy = Math.Round(goalAmount - fromNew, 2, MidpointRounding.AwayFromZero);

            destAcc.Balance = Math.Round(destAcc.Balance + creditAmount, 2, MidpointRounding.AwayFromZero);
            destAcc.UpdatedAt = DateTime.UtcNow;
            await _accountRepo.UpdateAsync(destAcc);
            await _accountRepo.SaveAsync();

            if (fromLegacy > 0m && legacyAcc != null)
            {
                legacyAcc.Balance = Math.Round(legacyAcc.Balance - fromLegacy, 2, MidpointRounding.AwayFromZero);
                legacyAcc.UpdatedAt = DateTime.UtcNow;
                await _accountRepo.UpdateAsync(legacyAcc);
                await _accountRepo.SaveAsync();
            }

            if (fromNew > 0m)
            {
                goal.ContributedAmount = Math.Round(goal.ContributedAmount - fromNew, 2, MidpointRounding.AwayFromZero);
                goal.UpdatedAt = DateTime.UtcNow;
                await _goalRepo.UpdateAsync(goal);
                await _goalRepo.SaveAsync();
            }

            // A mixed withdrawal has two real sources. Keep one wallet entry per source
            // so the legacy account statement never attributes new goal cash to it.
            var legacyCredit = fromLegacy == 0m ? 0m
                : fromNew == 0m ? creditAmount
                : Math.Round(creditAmount * fromLegacy / goalAmount, 2, MidpointRounding.AwayFromZero);
            var newCredit = creditAmount - legacyCredit;

            async Task<WalletTransaction> RecordWithdrawalPartAsync(decimal amount, decimal destinationAmount, int? sourceId)
            {
                var part = new WalletTransaction
                {
                    UserId = userId,
                    AccountId = sourceId,
                    ToAccountId = destAcc.Id,
                    Amount = amount,
                    Currency = goal.Currency,
                    ExchangeRate = effectiveRate,
                    DestinationAmount = destinationAmount,
                    Type = "Transfer",
                    Title = string.IsNullOrWhiteSpace(dto.Note) ? $"Withdrawn from goal: {goal.Name}" : dto.Note.Trim(),
                    Description = $"Returned from savings goal {goal.Name}",
                    Tags = $"goal:{goal.Id};goal_withdraw",
                    TransactionDate = effectiveDate,
                    CreatedAt = DateTime.UtcNow
                };
                await _walletTxRepo!.CreateAsync(part);
                await _walletTxRepo.SaveAsync();
                return part;
            }

            var primaryWalletTx = fromNew > 0m
                ? await RecordWithdrawalPartAsync(fromNew, newCredit, null)
                : await RecordWithdrawalPartAsync(fromLegacy, legacyCredit, legacyAcc!.Id);
            var secondaryWalletTx = fromNew > 0m && fromLegacy > 0m
                ? await RecordWithdrawalPartAsync(fromLegacy, legacyCredit, legacyAcc!.Id)
                : null;

            if (_goalTxRepo != null)
            {
                await _goalTxRepo.CreateAsync(new SavingsGoalTransaction
                {
                    UserId = userId,
                    SavingsGoalId = goal.Id,
                    Type = "withdraw",
                    Amount = goalAmount,
                    FromNewContributedAmount = fromNew,
                    FromLegacyAccountAmount = fromLegacy,
                    Currency = goal.Currency,
                    SourceAccountId = destAcc.Id,
                    SourceAmount = creditAmount,
                    SourceCurrency = destAcc.Currency,
                    ExchangeRate = effectiveRate,
                    WalletTransactionId = primaryWalletTx.Id,
                    SecondaryWalletTransactionId = secondaryWalletTx?.Id,
                    Date = effectiveDate,
                    Note = string.IsNullOrWhiteSpace(dto.Note) ? null : dto.Note.Trim(),
                    IdempotencyKey = idempotencyKey,
                    CreatedAt = DateTime.UtcNow
                });
                await _goalTxRepo.SaveAsync();
            }
        }

        public async Task<SavingsGoalDto> SpendFromGoalAsync(string userId, int goalId, SpendGoalDto dto)
        {
            var goalAmount = Math.Round(dto.Amount, 2, MidpointRounding.AwayFromZero);
            if (goalAmount <= 0m)
                throw new ArgumentException("Spend amount must be greater than zero.");
            if (dto.CategoryId <= 0)
                throw new ArgumentException("Expense category is required.");
            if (_walletTxRepo == null)
                throw new InvalidOperationException("Wallet transaction repository is required for goal spending.");

            var idempotencyKey = string.IsNullOrWhiteSpace(dto.IdempotencyKey) ? null : dto.IdempotencyKey.Trim();
            if (idempotencyKey != null && _goalTxRepo != null)
            {
                var existing = await _goalTxRepo.GetAsync(
                    t => t.UserId == userId && t.SavingsGoalId == goalId && t.IdempotencyKey == idempotencyKey && !t.IsDeleted,
                    isTracking: false);
                if (existing != null)
                {
                    if (!string.Equals(existing.Type, "spend", StringComparison.OrdinalIgnoreCase) ||
                        existing.Amount != goalAmount ||
                        existing.CategoryId != dto.CategoryId)
                    {
                        throw new InvalidOperationException("Idempotency key conflict: request parameters do not match the original operation.");
                    }
                    return await GetGoalByIdAsync(userId, goalId);
                }
            }

            if (_categoryRepo != null)
            {
                var category = await _categoryRepo.GetAsync(
                    c => c.Id == dto.CategoryId && c.IsActive && (c.UserId == null || c.UserId == userId),
                    isTracking: false)
                    ?? throw new KeyNotFoundException("Expense category was not found.");
            }

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: true)
                    ?? throw new KeyNotFoundException("Savings goal was not found.");

                Account? legacyAcc = null;
                if (goal.LegacySavingsAccountId.HasValue)
                {
                    legacyAcc = await _accountRepo.GetAsync(
                        a => a.Id == goal.LegacySavingsAccountId.Value && a.UserId == userId && !a.IsDeleted,
                        isTracking: true);
                }

                var totalDirectCash = Math.Round(goal.ContributedAmount + (legacyAcc?.Balance ?? 0m), 2, MidpointRounding.AwayFromZero);
                if (goalAmount > totalDirectCash)
                    throw new InvalidOperationException("Spend amount exceeds direct goal cash contributions. Linked gold and certificates cannot be spent directly.");

                var fromNew = Math.Min(goal.ContributedAmount, goalAmount);
                var fromLegacy = Math.Round(goalAmount - fromNew, 2, MidpointRounding.AwayFromZero);
                var effectiveDate = dto.Date.HasValue ? DateTime.SpecifyKind(dto.Date.Value, DateTimeKind.Utc) : DateTime.UtcNow;

                async Task<WalletTransaction> RecordExpensePartAsync(decimal amount, int? sourceId)
                {
                    var part = new WalletTransaction
                    {
                        UserId = userId,
                        AccountId = sourceId,
                        Amount = amount,
                        Currency = goal.Currency,
                        ExchangeRate = 1.0m,
                        Type = "Expense",
                        CategoryId = dto.CategoryId,
                        Title = string.IsNullOrWhiteSpace(dto.Note) ? $"Goal spent: {goal.Name}" : dto.Note.Trim(),
                        Description = $"Spent directly from savings goal {goal.Name}",
                        Tags = $"goal:{goal.Id};goal_spend",
                        TransactionDate = effectiveDate,
                        CreatedAt = DateTime.UtcNow
                    };
                    await _walletTxRepo!.CreateAsync(part);
                    await _walletTxRepo.SaveAsync();
                    return part;
                }

                var primaryWalletTx = fromNew > 0m
                    ? await RecordExpensePartAsync(fromNew, null)
                    : await RecordExpensePartAsync(fromLegacy, legacyAcc!.Id);
                var secondaryWalletTx = fromNew > 0m && fromLegacy > 0m
                    ? await RecordExpensePartAsync(fromLegacy, legacyAcc!.Id)
                    : null;

                if (fromLegacy > 0m && legacyAcc != null)
                {
                    legacyAcc.Balance = Math.Round(legacyAcc.Balance - fromLegacy, 2, MidpointRounding.AwayFromZero);
                    legacyAcc.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(legacyAcc);
                    await _accountRepo.SaveAsync();
                }

                if (fromNew > 0m)
                {
                    goal.ContributedAmount = Math.Round(goal.ContributedAmount - fromNew, 2, MidpointRounding.AwayFromZero);
                    goal.UpdatedAt = DateTime.UtcNow;
                    await _goalRepo.UpdateAsync(goal);
                    await _goalRepo.SaveAsync();
                }

                if (_goalTxRepo != null)
                {
                    await _goalTxRepo.CreateAsync(new SavingsGoalTransaction
                    {
                        UserId = userId,
                        SavingsGoalId = goal.Id,
                        Type = "spend",
                        Amount = goalAmount,
                        FromNewContributedAmount = fromNew,
                        FromLegacyAccountAmount = fromLegacy,
                        Currency = goal.Currency,
                        CategoryId = dto.CategoryId,
                        ExchangeRate = 1.0m,
                        WalletTransactionId = primaryWalletTx.Id,
                        SecondaryWalletTransactionId = secondaryWalletTx?.Id,
                        Date = effectiveDate,
                        Note = string.IsNullOrWhiteSpace(dto.Note) ? null : dto.Note.Trim(),
                        IdempotencyKey = idempotencyKey,
                        CreatedAt = DateTime.UtcNow
                    });
                    await _goalTxRepo.SaveAsync();
                }

                var updatedGoal = await GetGoalByIdAsync(userId, goalId);
                if (dbTx != null) await _accountRepo.CommitTransactionAsync();
                return updatedGoal;
            }
            catch (Exception ex) when (idempotencyKey != null && _goalTxRepo != null && IsUniqueConstraintViolation(ex))
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                var existing = await _goalTxRepo.GetAsync(
                    t => t.UserId == userId && t.SavingsGoalId == goalId && t.IdempotencyKey == idempotencyKey && !t.IsDeleted,
                    isTracking: false);
                if (existing != null)
                {
                    if (!string.Equals(existing.Type, "spend", StringComparison.OrdinalIgnoreCase) ||
                        existing.Amount != goalAmount ||
                        existing.CategoryId != dto.CategoryId)
                    {
                        throw new InvalidOperationException("Idempotency key conflict: request parameters do not match the original operation.");
                    }
                    return await GetGoalByIdAsync(userId, goalId);
                }
                throw;
            }
            catch
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                throw;
            }
            finally
            {
                if (dbTx != null) await dbTx.DisposeAsync();
            }
        }

        public async Task<SavingsGoalDto> ReverseGoalTransactionAsync(string userId, int goalId, int transactionId)
        {
            if (_goalTxRepo == null)
                throw new InvalidOperationException("Goal transaction ledger is not configured.");

            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: true)
                    ?? throw new KeyNotFoundException("Savings goal was not found.");

                var tx = await _goalTxRepo.GetAsync(
                    t => t.Id == transactionId && t.UserId == userId && t.SavingsGoalId == goalId && !t.IsDeleted,
                    isTracking: true)
                    ?? throw new KeyNotFoundException("Goal transaction was not found.");

                var txType = (tx.Type ?? string.Empty).ToLowerInvariant();
                if (txType is "top_up" or "external_initial")
                {
                    if (goal.ContributedAmount < tx.Amount)
                        throw new InvalidOperationException("Cannot reverse this contribution because part of its balance has already been withdrawn or spent.");

                    if (txType == "top_up" && tx.SourceAccountId.HasValue)
                    {
                        var sourceAcc = await _accountRepo.GetAsync(
                            a => a.Id == tx.SourceAccountId.Value && a.UserId == userId && !a.IsDeleted,
                            isTracking: true)
                            ?? throw new InvalidOperationException("Original source account is no longer active.");
                        var refundAmount = tx.SourceAmount ?? tx.Amount;
                        sourceAcc.Balance = Math.Round(sourceAcc.Balance + refundAmount, 2, MidpointRounding.AwayFromZero);
                        sourceAcc.UpdatedAt = DateTime.UtcNow;
                        await _accountRepo.UpdateAsync(sourceAcc);
                        await _accountRepo.SaveAsync();
                    }

                    goal.ContributedAmount = Math.Round(goal.ContributedAmount - tx.Amount, 2, MidpointRounding.AwayFromZero);
                }
                else if (txType is "withdraw" or "spend")
                {
                    if (txType == "withdraw" && tx.SourceAccountId.HasValue)
                    {
                        var destAcc = await _accountRepo.GetAsync(
                            a => a.Id == tx.SourceAccountId.Value && a.UserId == userId && !a.IsDeleted,
                            isTracking: true)
                            ?? throw new InvalidOperationException("Destination account is no longer active.");
                        var clawback = tx.SourceAmount ?? tx.Amount;
                        if (destAcc.Balance < clawback)
                            throw new InvalidOperationException($"Insufficient balance in {destAcc.Name} to reverse this withdrawal.");
                        destAcc.Balance = Math.Round(destAcc.Balance - clawback, 2, MidpointRounding.AwayFromZero);
                        destAcc.UpdatedAt = DateTime.UtcNow;
                        await _accountRepo.UpdateAsync(destAcc);
                        await _accountRepo.SaveAsync();
                    }

                    var restoreNew = (tx.FromNewContributedAmount > 0m || tx.FromLegacyAccountAmount > 0m)
                        ? tx.FromNewContributedAmount
                        : tx.Amount;
                    var restoreLegacy = tx.FromLegacyAccountAmount;

                    if (restoreNew > 0m)
                    {
                        goal.ContributedAmount = Math.Round(goal.ContributedAmount + restoreNew, 2, MidpointRounding.AwayFromZero);
                    }
                    if (restoreLegacy > 0m && goal.LegacySavingsAccountId.HasValue)
                    {
                        var legacyAcc = await _accountRepo.GetAsync(
                            a => a.Id == goal.LegacySavingsAccountId.Value && a.UserId == userId && !a.IsDeleted,
                            isTracking: true)
                            ?? throw new InvalidOperationException("Linked legacy savings account is no longer active.");
                        legacyAcc.Balance = Math.Round(legacyAcc.Balance + restoreLegacy, 2, MidpointRounding.AwayFromZero);
                        legacyAcc.UpdatedAt = DateTime.UtcNow;
                        await _accountRepo.UpdateAsync(legacyAcc);
                        await _accountRepo.SaveAsync();
                    }
                }
                else
                {
                    throw new InvalidOperationException($"Transaction type '{tx.Type}' cannot be reversed.");
                }

                if (_walletTxRepo != null)
                {
                    foreach (var walletTxId in new[] { tx.WalletTransactionId, tx.SecondaryWalletTransactionId })
                    {
                        if (!walletTxId.HasValue) continue;
                        var walletTx = await _walletTxRepo.GetAsync(
                            w => w.Id == walletTxId.Value && w.UserId == userId && !w.IsDeleted,
                            isTracking: true);
                        if (walletTx == null) continue;
                        walletTx.IsDeleted = true;
                        walletTx.UpdatedAt = DateTime.UtcNow;
                        await _walletTxRepo.UpdateAsync(walletTx);
                        await _walletTxRepo.SaveAsync();
                    }
                }

                tx.IsDeleted = true;
                tx.UpdatedAt = DateTime.UtcNow;
                await _goalTxRepo.UpdateAsync(tx);
                await _goalTxRepo.SaveAsync();

                goal.UpdatedAt = DateTime.UtcNow;
                await _goalRepo.UpdateAsync(goal);
                await _goalRepo.SaveAsync();

                var updatedGoal = await GetGoalByIdAsync(userId, goalId);
                if (dbTx != null) await _accountRepo.CommitTransactionAsync();
                return updatedGoal;
            }
            catch
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                throw;
            }
            finally
            {
                if (dbTx != null) await dbTx.DisposeAsync();
            }
        }

        public async Task<SavingsGoalDto> LinkGoldToGoalAsync(string userId, int goalId, int goldAccountId)
        {
            if (_goldLinkRepo == null)
                throw new InvalidOperationException("Gold goal linking is not configured.");

            var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: false)
                ?? throw new KeyNotFoundException("Savings goal was not found.");

            var goldAcc = await _accountRepo.GetAsync(
                a => a.Id == goldAccountId && a.UserId == userId && !a.IsDeleted,
                isTracking: false)
                ?? throw new KeyNotFoundException("Gold account was not found.");

            if (!string.Equals(goldAcc.Type, "gold", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Selected account is not a gold asset.");

            if (!string.Equals(goldAcc.Currency, goal.Currency, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException($"Gold currency ({goldAcc.Currency}) must match goal currency ({goal.Currency}).");

            var existing = await _goldLinkRepo.GetAsync(
                l => l.UserId == userId && l.GoldAccountId == goldAccountId && l.SavingsGoalId == goalId,
                isTracking: false);

            if (existing == null)
            {
                await _goldLinkRepo.CreateAsync(new GoldGoalLink
                {
                    UserId = userId,
                    GoldAccountId = goldAccountId,
                    SavingsGoalId = goalId,
                    CreatedAt = DateTime.UtcNow
                });
                await _goldLinkRepo.SaveAsync();
            }

            return await GetGoalByIdAsync(userId, goalId);
        }

        public async Task<SavingsGoalDto> UnlinkGoldFromGoalAsync(string userId, int goalId, int goldAccountId)
        {
            if (_goldLinkRepo == null)
                throw new InvalidOperationException("Gold goal linking is not configured.");

            var existing = await _goldLinkRepo.GetAsync(
                l => l.UserId == userId && l.GoldAccountId == goldAccountId && l.SavingsGoalId == goalId,
                isTracking: true);

            if (existing != null)
            {
                await _goldLinkRepo.DeleteAsync(existing);
                await _goldLinkRepo.SaveAsync();
            }

            return await GetGoalByIdAsync(userId, goalId);
        }

        public async Task<bool> DeleteGoalAsync(string userId, int goalId, int? destinationAccountId = null, decimal? exchangeRate = null)
        {
            var dbTx = await _accountRepo.BeginTransactionAsync();
            try
            {
                var goal = await _goalRepo.GetAsync(g => g.Id == goalId && g.UserId == userId && !g.IsDeleted, isTracking: true);
                if (goal == null) return false;

                Account? legacyAcc = null;
                if (goal.LegacySavingsAccountId.HasValue)
                {
                    legacyAcc = await _accountRepo.GetAsync(
                        a => a.Id == goal.LegacySavingsAccountId.Value && a.UserId == userId && !a.IsDeleted,
                        isTracking: true);
                }

                var totalDirectCash = Math.Round(goal.ContributedAmount + (legacyAcc?.Balance ?? 0m), 2, MidpointRounding.AwayFromZero);
                if (totalDirectCash > 0m)
                {
                    if (!destinationAccountId.HasValue)
                        throw new InvalidOperationException("Goal has remaining direct funds. Transfer them to a liquid account before deleting.");

                    await WithdrawGoalInternalAsync(userId, goal, new WithdrawGoalDto
                    {
                        Amount = totalDirectCash,
                        DestinationAccountId = destinationAccountId.Value,
                        ExchangeRate = exchangeRate,
                        Note = $"Returned on deleting goal: {goal.Name}"
                    });
                }

                if (legacyAcc != null)
                {
                    legacyAcc.IsDeleted = true;
                    legacyAcc.UpdatedAt = DateTime.UtcNow;
                    await _accountRepo.UpdateAsync(legacyAcc);
                    await _accountRepo.SaveAsync();
                }

                goal.IsDeleted = true;
                goal.UpdatedAt = DateTime.UtcNow;
                await _goalRepo.UpdateAsync(goal);
                await _goalRepo.SaveAsync();

                var links = await _goalLinkRepo.GetAllAsync(
                    l => l.UserId == userId && (l.SavingsGoalId == goalId || (goal.LegacySavingsAccountId != null && l.GoalAccountId == goal.LegacySavingsAccountId)),
                    isTracking: true);
                if (links.Count > 0)
                {
                    await _goalLinkRepo.DeleteRangeAsync(links);
                    await _goalLinkRepo.SaveAsync();
                }

                if (_goldLinkRepo != null)
                {
                    var goldLinks = await _goldLinkRepo.GetAllAsync(
                        l => l.UserId == userId && l.SavingsGoalId == goalId,
                        isTracking: true);
                    if (goldLinks.Count > 0)
                    {
                        await _goldLinkRepo.DeleteRangeAsync(goldLinks);
                        await _goldLinkRepo.SaveAsync();
                    }
                }

                if (dbTx != null) await _accountRepo.CommitTransactionAsync();
                return true;
            }
            catch
            {
                if (dbTx != null) await _accountRepo.RollbackTransactionAsync();
                throw;
            }
            finally
            {
                if (dbTx != null) await dbTx.DisposeAsync();
            }
        }

        private static bool IsUniqueConstraintViolation(Exception ex)
        {
            for (var current = ex; current != null; current = current.InnerException)
            {
                var msg = current.Message ?? string.Empty;
                if (msg.Contains("UNIQUE constraint failed", StringComparison.OrdinalIgnoreCase) ||
                    msg.Contains("Cannot insert duplicate key", StringComparison.OrdinalIgnoreCase) ||
                    msg.Contains("duplicate key value violates unique constraint", StringComparison.OrdinalIgnoreCase))
                {
                    return true;
                }
            }
            return false;
        }
    }
}
