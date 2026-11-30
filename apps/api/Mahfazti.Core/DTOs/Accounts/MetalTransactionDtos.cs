using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.DTOs.Accounts
{
    public class CreateMetalTransactionDto
    {
        [Required]
        public string Type { get; set; } = "Buy"; // Buy, Sell, Disposal

        [Required]
        public string Karat { get; set; } = "21";

        [Range(0.001, 1000000)]
        public decimal WeightGrams { get; set; }

        public decimal PricePerGram { get; set; } = 0.0m;

        public decimal TotalAmount { get; set; } = 0.0m;

        public string? Currency { get; set; }

        public decimal? ExchangeRateToAccountCurrency { get; set; }

        /// <summary>
        /// Financial account to debit (for Buy) or credit (for Sell).
        /// Null means "Not from an account" / "Given away - no money came in".
        /// </summary>
        public int? FinancialAccountId { get; set; }

        public DateTime? TransactionDate { get; set; }

        public string? Notes { get; set; }
    }

    public class MetalTransactionDto
    {
        public int Id { get; set; }
        public int AccountId { get; set; }
        public string Type { get; set; } = "Buy";
        public string Karat { get; set; } = "21";
        public decimal WeightGrams { get; set; }
        public decimal PricePerGram { get; set; }
        public decimal TotalAmount { get; set; }
        public string Currency { get; set; } = "EGP";
        public decimal ExchangeRateToAccountCurrency { get; set; } = 1.0m;
        public int? FinancialAccountId { get; set; }
        public string? FinancialAccountName { get; set; }
        public int? LinkedWalletTransactionId { get; set; }
        public DateTime TransactionDate { get; set; }
        public string? Notes { get; set; }
        public DateTime CreatedAt { get; set; }
        public decimal? CostBasisForSoldPortion { get; set; }
        public decimal? RealizedGainLoss { get; set; }
    }

    public class KaratBreakdownDto
    {
        public string Karat { get; set; } = string.Empty;
        public decimal WeightGrams { get; set; }
        public decimal? CurrentPricePerGram { get; set; }
        public decimal? CurrentValue { get; set; }
        public decimal TotalCostBasis { get; set; }
        public decimal AvgCostPerGram { get; set; }
        public decimal? UnrealizedGainLoss { get; set; }
        public decimal? UnrealizedGainLossPercentage { get; set; }
        public string ValuationMethod { get; set; } = "live"; // "live", "cached", "cost_basis", "unavailable"
    }

    public class MetalValuationPointDto
    {
        public DateTime RecordedAt { get; set; }
        public decimal Value { get; set; }
        public decimal WeightGrams { get; set; }
        public string Currency { get; set; } = "EGP";
        public string ValuationMethod { get; set; } = "unavailable";
    }

    public class MetalAccountDetailsDto
    {
        public int AccountId { get; set; }
        public string AccountName { get; set; } = string.Empty;
        public int IconCode { get; set; }
        public string Currency { get; set; } = "EGP";
        public string MetalType { get; set; } = "gold"; // gold or silver
        public decimal TotalWeightGrams { get; set; }
        public decimal CurrentEstimatedValue { get; set; }
        public decimal TotalCostBasis { get; set; }
        public decimal? UnrealizedGainLoss { get; set; }
        public decimal? UnrealizedGainLossPercentage { get; set; }
        public DateTime PriceUpdatedAt { get; set; }
        public bool IsPriceLive { get; set; }
        public string PriceSource { get; set; } = "gold-api.com";
        public string OverallValuationMethod { get; set; } = "live"; // "live", "cached", "cost_basis", "mixed", "unavailable", "zero"
        public bool UseManualSellingPrice { get; set; }
        public decimal? ManualSellingPricePerGram { get; set; }
        public decimal? ManualEstimatedValue { get; set; }
        public bool ExcludeFromTotal { get; set; }
        public List<KaratBreakdownDto> KaratBreakdown { get; set; } = new();
        public List<MetalTransactionDto> Transactions { get; set; } = new();
    }

    public class UpdateMetalSettingsDto
    {
        public string? Name { get; set; }
        public int? IconCode { get; set; }
        public string? Currency { get; set; }
        public bool? ExcludeFromTotal { get; set; }
        public bool? UseManualSellingPrice { get; set; }
        public decimal? ManualSellingPricePerGram { get; set; }
    }

    public class MetalPriceQuotesDto
    {
        public string Currency { get; set; } = "USD";
        public DateTime UpdatedAt { get; set; }
        public bool IsLive { get; set; }
        public string Source { get; set; } = "gold-api.com";
        public decimal GoldPricePerOunceUsd { get; set; }
        public decimal SilverPricePerOunceUsd { get; set; }
        public Dictionary<string, decimal> GoldPricePerGramByKarat { get; set; } = new();
        public Dictionary<string, decimal> SilverPricePerGramByKarat { get; set; } = new();

        // Independent status and timestamps per metal
        public bool IsGoldLive { get; set; }
        public bool IsSilverLive { get; set; }
        public bool IsRatesLive { get; set; }
        public string GoldSource { get; set; } = "unavailable";
        public string SilverSource { get; set; } = "unavailable";
        public DateTime? GoldUpdatedAt { get; set; }
        public DateTime? SilverUpdatedAt { get; set; }
        public DateTime? RatesUpdatedAt { get; set; }

        public bool GetIsMetalLive(string metalType)
        {
            return string.Equals(metalType, "silver", StringComparison.OrdinalIgnoreCase) ? IsSilverLive : IsGoldLive;
        }

        public string GetMetalSource(string metalType)
        {
            return string.Equals(metalType, "silver", StringComparison.OrdinalIgnoreCase) ? SilverSource : GoldSource;
        }

        public DateTime GetMetalUpdatedAt(string metalType)
        {
            var dt = string.Equals(metalType, "silver", StringComparison.OrdinalIgnoreCase) ? SilverUpdatedAt : GoldUpdatedAt;
            return dt ?? UpdatedAt;
        }
    }
}
