using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.CreditCards;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Core.Services
{
    public interface ICreditCardInstallmentReconciler
    {
        Task ReconcileAsync(string userId, int cardAccountId);

        CreditCardAllocationResult ComputeAllocation(
            Account card,
            List<CreditCardStatement> statements,
            List<CreditCardInstallmentItem> items,
            List<WalletTransaction> cardTxs);
    }

    public sealed class CreditCardAllocationResult
    {
        public List<CreditCardStatementDto> Statements { get; init; } = new();
        public Dictionary<int, (decimal Paid, decimal Remaining, string Status, DateTime? PaidDate, int? StatementId)> ItemStates { get; init; } = new();
    }

    /// <summary>
    /// Unified, deterministic allocation between CreditCardStatements and CreditCardInstallmentItems:
    /// - Installments with DueDate <= statement.ClosingDate belong to that statement (billed).
    /// - A payment toward a statement covers the statement AND its billed installments (after non-installment statement portion),
    ///   without double-deducting debt or consuming the payment twice.
    /// - A payment explicitly tagged with a billed installment (inst:{id}) also counts toward the statement that billed it.
    /// - Payments for unbilled installments (DueDate > latest statement ClosingDate) do not mark past statements paid.
    /// </summary>
    public sealed class CreditCardInstallmentReconciler : ICreditCardInstallmentReconciler
    {
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<WalletTransaction> _txRepo;
        private readonly IRepository<CreditCardStatement> _statementRepo;
        private readonly IRepository<CreditCardInstallmentPlan> _planRepo;
        private readonly IRepository<CreditCardInstallmentItem> _itemRepo;

        public CreditCardInstallmentReconciler(
            IRepository<Account> accountRepo,
            IRepository<WalletTransaction> txRepo,
            IRepository<CreditCardStatement> statementRepo,
            IRepository<CreditCardInstallmentPlan> planRepo,
            IRepository<CreditCardInstallmentItem> itemRepo)
        {
            _accountRepo = accountRepo;
            _txRepo = txRepo;
            _statementRepo = statementRepo;
            _planRepo = planRepo;
            _itemRepo = itemRepo;
        }

        public async Task ReconcileAsync(string userId, int cardAccountId)
        {
            var card = await _accountRepo.GetAsync(
                a => a.Id == cardAccountId && a.UserId == userId && !a.IsDeleted,
                isTracking: false);
            if (card == null || !string.Equals(card.Type, "credit_card", StringComparison.OrdinalIgnoreCase))
                return;

            var statements = (await _statementRepo.GetAllAsync(
                s => s.AccountId == cardAccountId && s.UserId == userId && !s.IsDeleted,
                isTracking: false)) ?? new List<CreditCardStatement>();

            var plans = (await _planRepo.GetAllAsync(
                p => p.AccountId == cardAccountId && p.UserId == userId && !p.IsDeleted,
                isTracking: false)) ?? new List<CreditCardInstallmentPlan>();

            var planIds = plans.Select(p => p.Id).ToHashSet();
            if (planIds.Count == 0) return;

            var items = (await _itemRepo.GetAllAsync(
                i => planIds.Contains(i.PlanId) && !i.IsDeleted,
                isTracking: true)) ?? new List<CreditCardInstallmentItem>();
            if (items.Count == 0) return;

            var cardTxs = (await _txRepo.GetAllAsync(
                t => t.UserId == userId && !t.IsDeleted && (t.AccountId == cardAccountId || t.ToAccountId == cardAccountId),
                isTracking: false)) ?? new List<WalletTransaction>();

            var allocation = ComputeAllocation(card, statements, items, cardTxs);
            bool anyChanged = false;

            foreach (var item in items)
            {
                if (!allocation.ItemStates.TryGetValue(item.Id, out var state)) continue;
                if (!string.Equals(item.Status, state.Status, StringComparison.OrdinalIgnoreCase) ||
                    item.PaidDate != state.PaidDate ||
                    item.StatementId != state.StatementId)
                {
                    item.Status = state.Status;
                    item.PaidDate = state.PaidDate;
                    item.StatementId = state.StatementId;
                    await _itemRepo.UpdateAsync(item);
                    anyChanged = true;
                }
            }

            if (anyChanged)
            {
                await _itemRepo.SaveAsync();
            }
        }

        public CreditCardAllocationResult ComputeAllocation(
            Account card,
            List<CreditCardStatement> statements,
            List<CreditCardInstallmentItem> items,
            List<WalletTransaction> cardTxs)
        {
            var orderedStmts = statements
                .Where(s => !s.IsDeleted)
                .OrderBy(s => s.ClosingDate)
                .ThenBy(s => s.Id)
                .ToList();

            var orderedItems = items
                .Where(i => !i.IsDeleted)
                .OrderBy(i => i.DueDate)
                .ThenBy(i => i.InstallmentNumber)
                .ThenBy(i => i.Id)
                .ToList();

            // 1. Assign each installment item to the earliest active statement whose DueDate >= item.DueDate
            //    (re-evaluated on every reconcile so backdated statements added later claim their installments).
            var itemToStmtId = new Dictionary<int, int?>();
            var stmtBilledItems = orderedStmts.ToDictionary(s => s.Id, _ => new List<CreditCardInstallmentItem>());

            foreach (var item in orderedItems)
            {
                var matchingStmt = orderedStmts.FirstOrDefault(s => item.DueDate <= s.DueDate);
                itemToStmtId[item.Id] = matchingStmt?.Id;
                if (matchingStmt != null)
                {
                    stmtBilledItems[matchingStmt.Id].Add(item);
                }
            }

            var repayments = cardTxs
                .Where(t => !t.IsDeleted &&
                            (t.Tags == null || !t.Tags.Contains("balance_adjustment", StringComparison.OrdinalIgnoreCase)) &&
                            ((string.Equals(t.Type, "Transfer", StringComparison.OrdinalIgnoreCase) && t.ToAccountId == card.Id) ||
                             (string.Equals(t.Type, "Income", StringComparison.OrdinalIgnoreCase) && t.AccountId == card.Id) ||
                             (string.Equals(t.Type, "Deposit", StringComparison.OrdinalIgnoreCase) && t.AccountId == card.Id)))
                .OrderBy(t => t.TransactionDate)
                .ThenBy(t => t.Id)
                .ToList();

            var itemPaid = orderedItems.ToDictionary(i => i.Id, _ => 0m);
            var itemPaidDate = new Dictionary<int, DateTime?>();
            var stmtPaid = orderedStmts.ToDictionary(s => s.Id, s => s.IsMarkedPaid ? s.StatementAmount : 0m);
            decimal unallocatedPool = 0m;
            DateTime? latestUnallocatedDate = null;

            // 2. Apply repayments in chronological order
            foreach (var r in repayments)
            {
                var amount = ResolveRepaymentInCardCurrency(r, card.Currency);
                if (amount <= 0m) continue;

                var explicitInstId = ParseTaggedId(r.Tags, "inst:");
                var explicitStmtId = ParseTaggedId(r.Tags, "stmt:");

                if (explicitInstId.HasValue && itemPaid.ContainsKey(explicitInstId.Value))
                {
                    var targetItem = orderedItems.First(i => i.Id == explicitInstId.Value);
                    var neededOnItem = Math.Max(0m, targetItem.Amount - itemPaid[targetItem.Id]);
                    var applyToItem = Math.Min(amount, neededOnItem);
                    itemPaid[targetItem.Id] += applyToItem;
                    if (applyToItem > 0m) itemPaidDate[targetItem.Id] = r.TransactionDate;

                    // If this installment is billed inside a statement, the payment also reduces that statement's balance!
                    var parentStmtId = itemToStmtId[targetItem.Id];
                    if (parentStmtId.HasValue)
                    {
                        var parentStmt = orderedStmts.First(s => s.Id == parentStmtId.Value);
                        var stmtRoom = Math.Max(0m, parentStmt.StatementAmount - stmtPaid[parentStmt.Id]);
                        var applyToStmt = Math.Min(amount, stmtRoom);
                        stmtPaid[parentStmt.Id] += applyToStmt;
                    }

                    var excess = amount - applyToItem;
                    if (excess > 0m)
                    {
                        unallocatedPool += excess;
                        latestUnallocatedDate = r.TransactionDate;
                    }
                }
                else if (explicitStmtId.HasValue && stmtPaid.ContainsKey(explicitStmtId.Value))
                {
                    var targetStmt = orderedStmts.First(s => s.Id == explicitStmtId.Value);
                    var stmtRoom = Math.Max(0m, targetStmt.StatementAmount - stmtPaid[targetStmt.Id]);
                    var applyToStmt = Math.Min(amount, stmtRoom);
                    stmtPaid[targetStmt.Id] += applyToStmt;

                    var excess = amount - applyToStmt;
                    if (excess > 0m)
                    {
                        unallocatedPool += excess;
                        latestUnallocatedDate = r.TransactionDate;
                    }
                }
                else
                {
                    // Untagged repayment: covers statements in window/chronological order first, excess goes to unallocatedPool
                    decimal remainingRepay = amount;
                    foreach (var stmt in orderedStmts)
                    {
                        if (remainingRepay <= 0m) break;
                        if (r.TransactionDate < stmt.CycleStartDate) continue;

                        var stmtRoom = Math.Max(0m, stmt.StatementAmount - stmtPaid[stmt.Id]);
                        if (stmtRoom <= 0m) continue;

                        var apply = Math.Min(remainingRepay, stmtRoom);
                        stmtPaid[stmt.Id] += apply;
                        remainingRepay -= apply;
                    }

                    if (remainingRepay > 0m)
                    {
                        unallocatedPool += remainingRepay;
                        latestUnallocatedDate = r.TransactionDate;
                    }
                }

                latestUnallocatedDate ??= r.TransactionDate;
            }

            // 3. Propagate each statement's paid amount into its billed installments (after non-installment statement portion)
            foreach (var stmt in orderedStmts)
            {
                if (stmt.IsMarkedPaid) continue;
                var billed = stmtBilledItems[stmt.Id];
                if (billed.Count == 0) continue;

                var billedTotal = billed.Sum(i => i.Amount);
                var nonInstallmentPortion = Math.Max(0m, stmt.StatementAmount - billedTotal);
                var alreadyDirectlyPaidOnBilled = billed.Sum(i => itemPaid[i.Id]);
                var totalAvailableForBilled = Math.Max(0m, stmtPaid[stmt.Id] - nonInstallmentPortion);
                var extraFromStmt = Math.Max(0m, totalAvailableForBilled - alreadyDirectlyPaidOnBilled);

                foreach (var item in billed)
                {
                    if (extraFromStmt <= 0m) break;
                    var needed = Math.Max(0m, item.Amount - itemPaid[item.Id]);
                    if (needed <= 0m) continue;
                    var apply = Math.Min(needed, extraFromStmt);
                    itemPaid[item.Id] += apply;
                    extraFromStmt -= apply;
                    if (!itemPaidDate.ContainsKey(item.Id))
                    {
                        itemPaidDate[item.Id] = repayments.LastOrDefault()?.TransactionDate;
                    }
                }
            }

            // 4. Allocate any remaining unallocatedPool FIFO across unpaid items
            if (unallocatedPool > 0m)
            {
                foreach (var item in orderedItems)
                {
                    if (unallocatedPool <= 0m) break;
                    var needed = Math.Max(0m, item.Amount - itemPaid[item.Id]);
                    if (needed <= 0m) continue;
                    var apply = Math.Min(needed, unallocatedPool);
                    itemPaid[item.Id] += apply;
                    unallocatedPool -= apply;
                    if (latestUnallocatedDate.HasValue)
                    {
                        itemPaidDate[item.Id] = latestUnallocatedDate;
                    }
                }
            }

            // 5. Build statement DTOs & item states
            var now = DateTime.UtcNow;
            var stmtDtos = new List<CreditCardStatementDto>();
            foreach (var stmt in orderedStmts)
            {
                var paid = Math.Min(stmt.StatementAmount, stmtPaid[stmt.Id]);
                var remaining = Math.Max(0m, stmt.StatementAmount - paid);
                string status;
                if (stmt.StatementAmount <= 0m || remaining == 0m)
                {
                    status = "paid_in_full";
                }
                else if (paid > 0m)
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

                stmtDtos.Add(new CreditCardStatementDto
                {
                    Id = stmt.Id,
                    AccountId = stmt.AccountId,
                    CycleStartDate = stmt.CycleStartDate,
                    ClosingDate = stmt.ClosingDate,
                    DueDate = stmt.DueDate,
                    StatementAmount = stmt.StatementAmount,
                    PaidAmount = paid,
                    RemainingAmount = remaining,
                    Status = status,
                    Note = stmt.Note
                });
            }

            var itemStates = new Dictionary<int, (decimal Paid, decimal Remaining, string Status, DateTime? PaidDate, int? StatementId)>();
            foreach (var item in orderedItems)
            {
                var paid = Math.Min(item.Amount, itemPaid[item.Id]);
                var remaining = Math.Max(0m, item.Amount - paid);
                var isPaid = remaining == 0m && item.Amount > 0m;
                var status = isPaid ? "paid" : "upcoming";
                var paidDate = isPaid
                    ? (itemPaidDate.TryGetValue(item.Id, out var dt) ? dt : DateTime.UtcNow)
                    : null;

                itemStates[item.Id] = (paid, remaining, status, paidDate, itemToStmtId[item.Id]);
            }

            return new CreditCardAllocationResult
            {
                Statements = stmtDtos.OrderByDescending(s => s.ClosingDate).ToList(),
                ItemStates = itemStates
            };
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
    }
}
