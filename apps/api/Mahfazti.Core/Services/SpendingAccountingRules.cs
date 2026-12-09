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

        public static bool IsType(string? actual, string expected) =>
            string.Equals(actual, expected, StringComparison.OrdinalIgnoreCase);

        public static bool IsExcludedFromSpending(WalletTransaction t) =>
            !string.IsNullOrWhiteSpace(t.Tags) &&
            ExcludedTags.Any(tag => t.Tags.Contains(tag, StringComparison.OrdinalIgnoreCase));

        public static bool IsTransfer(WalletTransaction t) =>
            IsType(t.Type, "Transfer");

        public static bool IsExpense(WalletTransaction t) =>
            IsType(t.Type, "Withdrawal") || IsType(t.Type, "Expense");

        public static bool IsDepositOrIncome(WalletTransaction t) =>
            IsType(t.Type, "Deposit") || IsType(t.Type, "Income");

        /// <summary>
        /// A Deposit/Income transaction is treated as an expense refund when either
        /// tagged with "refund" OR recorded against a non-Income (i.e. Expense) category.
        /// </summary>
        public static bool IsRefundOnExpenseCategory(WalletTransaction t) =>
            IsDepositOrIncome(t) &&
            ((!string.IsNullOrWhiteSpace(t.Tags) &&
              t.Tags.Contains("refund", StringComparison.OrdinalIgnoreCase)) ||
             (t.Category != null && !IsType(t.Category.Type, "Income")));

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
