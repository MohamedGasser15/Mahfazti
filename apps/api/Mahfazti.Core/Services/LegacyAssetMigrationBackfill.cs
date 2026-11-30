using System;
using System.Collections.Generic;
using System.Linq;
using Mahfazti.Core.Entities;

namespace Mahfazti.Core.Services
{
    /// <summary>
    /// Mirrors the SQL backfill rules in <c>AddHasExplicitPurchasePrice</c> and
    /// <c>AddIsInitialFundingToAssetTx</c> for deterministic unit testing and in-memory verification.
    /// </summary>
    public static class LegacyAssetMigrationBackfill
    {
        public static void Apply(
            IReadOnlyList<Account> accounts,
            IReadOnlyList<AccountAssetTransaction> assetTxs,
            IReadOnlyList<WalletTransaction> walletTxs)
        {
            var walletById = walletTxs
                .Where(w => !w.IsDeleted)
                .ToDictionary(w => w.Id);

            // 1. Backfill HasExplicitPurchasePrice = true where purchase cost is reliably proven
            foreach (var a in accounts.Where(a => !a.IsDeleted && a.PurchasePrice.HasValue && a.PurchasePrice.Value > 0))
            {
                var hasEstimatedNote = assetTxs.Any(est =>
                    est.AccountId == a.Id &&
                    !est.IsDeleted &&
                    est.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase) &&
                    (est.Notes?.Contains("قيمة تقديرية", StringComparison.Ordinal) ?? false));

                if (hasEstimatedNote) continue;

                var hasCreationFundingTx = assetTxs.Any(tx =>
                    tx.AccountId == a.Id &&
                    !tx.IsDeleted &&
                    tx.OldValue == null &&
                    (tx.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) ||
                     tx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                     tx.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase)) &&
                    tx.FinancialAccountId.HasValue &&
                    tx.LinkedWalletTransactionId.HasValue &&
                    walletById.TryGetValue(tx.LinkedWalletTransactionId.Value, out var wt) &&
                    wt.AccountId == tx.FinancialAccountId.Value &&
                    wt.Type.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase) &&
                    Math.Abs(tx.Amount - a.PurchasePrice!.Value) < 0.01m &&
                    Math.Abs((tx.CreatedAt - a.CreatedAt).TotalSeconds) <= 60);

                var hasDistinctPurchaseCost = a.PurchaseDate.HasValue &&
                    Math.Abs(a.PurchasePrice!.Value - a.InitialBalance) >= 0.01m;

                var hasExplicitValuationNote = assetTxs.Any(val =>
                    val.AccountId == a.Id &&
                    !val.IsDeleted &&
                    val.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase) &&
                    (val.Notes?.Contains("بتكلفة شراء مسجلة", StringComparison.Ordinal) ?? false));

                if (hasCreationFundingTx || hasDistinctPurchaseCost || hasExplicitValuationNote)
                {
                    a.HasExplicitPurchasePrice = true;
                }
            }

            // 2. Backfill IsInitialFunding = true only on unambiguous creation-funding transactions
            var accountsById = accounts.Where(a => !a.IsDeleted).ToDictionary(a => a.Id);

            foreach (var tx in assetTxs)
            {
                if (tx.IsDeleted || tx.IsInitialFunding || tx.OldValue != null) continue;
                if (!(tx.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) ||
                      tx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                      tx.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase)))
                {
                    continue;
                }

                if (!tx.FinancialAccountId.HasValue || !tx.LinkedWalletTransactionId.HasValue) continue;
                if (!accountsById.TryGetValue(tx.AccountId, out var a)) continue;
                if (!a.PurchasePrice.HasValue || a.PurchasePrice.Value <= 0) continue;
                if (Math.Abs(tx.Amount - a.PurchasePrice.Value) >= 0.01m) continue;
                if (Math.Abs((tx.CreatedAt - a.CreatedAt).TotalSeconds) > 60) continue;

                if (!walletById.TryGetValue(tx.LinkedWalletTransactionId.Value, out var wt)) continue;
                if (wt.AccountId != tx.FinancialAccountId.Value ||
                    !wt.Type.Equals("Withdrawal", StringComparison.OrdinalIgnoreCase))
                {
                    continue;
                }

                var tags = wt.Tags ?? string.Empty;
                var hasAssetTag =
                    tags.Contains($"asset_id:{a.Id}", StringComparison.OrdinalIgnoreCase) ||
                    tags.Contains("asset_transfer", StringComparison.OrdinalIgnoreCase) ||
                    tags.Contains("asset_capital", StringComparison.OrdinalIgnoreCase) ||
                    tags.Contains("asset_purchase", StringComparison.OrdinalIgnoreCase);
                if (!hasAssetTag) continue;

                var hasEarlierTx = assetTxs.Any(prev =>
                    prev.AccountId == a.Id &&
                    !prev.IsDeleted &&
                    prev.Id < tx.Id &&
                    (prev.Type.Equals("TopUp", StringComparison.OrdinalIgnoreCase) ||
                     prev.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                     prev.Type.Equals("Buy", StringComparison.OrdinalIgnoreCase) ||
                     prev.Type.Equals("Valuation", StringComparison.OrdinalIgnoreCase)));

                if (hasEarlierTx) continue;

                tx.IsInitialFunding = true;
                if (!a.HasExplicitPurchasePrice)
                {
                    a.HasExplicitPurchasePrice = true;
                }
            }

            // 3. Preserve legacy Business AddCapital/WithdrawCapital market-balance adjustments
            foreach (var tx in assetTxs)
            {
                if (tx.IsDeleted || tx.IsInitialFunding) continue;
                if (!accountsById.TryGetValue(tx.AccountId, out var a)) continue;
                if (!string.Equals(a.PropertyCategory, "business", StringComparison.OrdinalIgnoreCase)) continue;
                if (tx.Type.Equals("AddCapital", StringComparison.OrdinalIgnoreCase) ||
                    tx.Type.Equals("WithdrawCapital", StringComparison.OrdinalIgnoreCase))
                {
                    tx.AdjustsMarketValue = true;
                }
            }
        }
    }
}
