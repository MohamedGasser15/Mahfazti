using System;
using System.Collections.Generic;

namespace Mahfazti.Core.DTOs.Accounts
{
    public class AssetTransactionDto
    {
        public int Id { get; set; }
        public int AccountId { get; set; }
        public string Type { get; set; } = string.Empty; // Valuation, Income, Expense, TopUp, Withdraw, AddCapital, WithdrawCapital, Buy, Sell
        public decimal Amount { get; set; }
        public decimal? OldValue { get; set; }
        public decimal ExchangeRate { get; set; } = 1.0m;
        public decimal? FinancialAccountAmount { get; set; }
        public string Currency { get; set; } = "EGP";
        public string? FinancialAccountCurrency { get; set; }
        public DateTime TransactionDate { get; set; }
        public string Title { get; set; } = string.Empty;
        public string? Notes { get; set; }
        public int? FinancialAccountId { get; set; }
        public string? FinancialAccountName { get; set; }
        public int? LinkedWalletTransactionId { get; set; }
        public int? LinkedAssetTransactionId { get; set; }
        public bool IsInitialFunding { get; set; }
        public DateTime CreatedAt { get; set; }
    }

    public class CreateAssetTransactionDto
    {
        public string Type { get; set; } = "Valuation"; // Valuation, Income, Expense, TopUp, Withdraw, AddCapital, WithdrawCapital, Buy, Sell
        public decimal Amount { get; set; }
        public DateTime? TransactionDate { get; set; }
        public string? Title { get; set; }
        public string? Notes { get; set; }
        public int? FinancialAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
        public decimal? NewAssetValue { get; set; }
        public bool IsPartialSale { get; set; } = false;
    }

    public class AssetAccountDetailsDto
    {
        public AccountDto Account { get; set; } = null!;
        public decimal CurrentValue { get; set; }
        public decimal? EstimatedValue { get; set; }
        public DateTime? LastValuationDate { get; set; }
        public decimal? PurchasePrice { get; set; }
        public DateTime? PurchaseDate { get; set; }
        public decimal TotalInvestedCapital { get; set; }
        public decimal TotalRevenues { get; set; }
        public decimal TotalExpenses { get; set; }
        public decimal NetOperatingProfit { get; set; }
        public decimal ValueDifference { get; set; }
        public bool HasReliableCostBasis { get; set; }
        public decimal? RealizedProfitLoss { get; set; }
        public decimal? SoldPrice { get; set; }
        public DateTime? SoldDate { get; set; }
        public decimal? SaleProceedsAmount { get; set; }
        public string? SaleProceedsCurrency { get; set; }
        public decimal? SaleExchangeRate { get; set; }
        public string? SaleFinancialAccountName { get; set; }
        public List<AssetTransactionDto> Transactions { get; set; } = new();
        public List<AssetValuePointDto> ValueHistory { get; set; } = new();
    }

    public class AssetValuePointDto
    {
        public DateTime Date { get; set; }
        public decimal Value { get; set; }
    }

    public class DeleteAssetRequestDto
    {
        public string Option { get; set; } = "writeOff"; // "transferToDefault" or "writeOff"
        public int? TargetFinancialAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
        public decimal? ExpectedAssetValue { get; set; }
        public decimal? ExpectedExchangeRate { get; set; }
    }
}
