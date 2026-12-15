using System;
using System.Linq;
using Mahfazti.Core.Entities;

namespace Mahfazti.Core.Services
{
    /// <summary>
    /// Shared accounting classification and currency conversion rules for
    /// both BudgetService and WalletService.GetSummaryAsync so Budget and
    /// Spending Breakdown always produce identical category and total figures.
    /// </summary>
    internal static class SpendingAccountingRules
    {
        private static readonly string[] ExcludedTags =
        {
            "asset_purchase",
            "asset_capital",
            "asset_transfer",
            "asset_sale",
            "asset_liquidation",
            "balance_adjustment",
            "opening_balance",
        };

        private static readonly char[] TagSeparators = { ',', ';', ' ', '\t', '\r', '\n' };

        public static bool IsType(string? actual, string expected) =>
            string.Equals(actual, expected, StringComparison.OrdinalIgnoreCase);

        public static bool HasExactTag(string? tags, string expectedTag)
        {
            if (string.IsNullOrWhiteSpace(tags)) return false;
            var tokens = tags.Split(TagSeparators, StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            return tokens.Any(token => string.Equals(token, expectedTag, StringComparison.OrdinalIgnoreCase));
        }

        public static bool IsExcludedFromSpending(WalletTransaction t) =>
            !string.IsNullOrWhiteSpace(t.Tags) &&
            ExcludedTags.Any(tag => HasExactTag(t.Tags, tag));

        public static bool IsTransfer(WalletTransaction t) =>
            IsType(t.Type, "Transfer");

        public static bool IsExpense(WalletTransaction t) =>
            IsType(t.Type, "Withdrawal") || IsType(t.Type, "Expense");

        public static bool IsDepositOrIncome(WalletTransaction t) =>
            IsType(t.Type, "Deposit") || IsType(t.Type, "Income");

        /// <summary>
        /// A Deposit/Income transaction is treated as an expense refund ONLY when
        /// it carries an explicit "refund" tag token.
        /// </summary>
        public static bool IsRefund(WalletTransaction t) =>
            IsDepositOrIncome(t) && HasExactTag(t.Tags, "refund");

        public static (decimal TotalDeposits, decimal TotalWithdrawals) ComputeCashflowTotals(
            System.Collections.Generic.IEnumerable<WalletTransaction> transactions,
            int? accountId = null)
        {
            decimal deposits = 0m;
            decimal withdrawals = 0m;
            foreach (var t in transactions)
            {
                if (IsExcludedFromSpending(t) || !TryResolveBaseRate(t, out var rate)) continue;
                if (IsTransfer(t))
                {
                    if (t.TransferFee > 0m && (!accountId.HasValue || t.AccountId == accountId.Value))
                        withdrawals += RoundBase(t.TransferFee * rate);
                    continue;
                }
                if (IsExpense(t))
                    withdrawals += RoundBase((t.Amount + Math.Max(0m, t.TransferFee)) * rate);
                else if (IsRefund(t))
                    withdrawals -= RoundBase(t.Amount * rate);
                else if (IsDepositOrIncome(t))
                    deposits += RoundBase(t.Amount * rate);
            }
            return (deposits, Math.Max(0m, withdrawals));
        }

        public static bool TryResolveBaseRate(WalletTransaction t, out decimal conversionRate)
        {
            if (string.IsNullOrWhiteSpace(t.Currency) ||
                string.Equals(t.Currency.Trim(), "EGP", StringComparison.OrdinalIgnoreCase))
            {
                conversionRate = 1.0m;
                return true;
            }

            if (t.ExchangeRate > 0m)
            {
                conversionRate = t.ExchangeRate;
                return true;
            }

            conversionRate = 0m;
            return false;
        }

        public static decimal RoundBase(decimal amount) =>
            Math.Round(amount, 2, MidpointRounding.AwayFromZero);
    }
}
