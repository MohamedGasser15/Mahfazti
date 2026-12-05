using System;

namespace Mahfazti.Core.DTOs.Accounts
{
    public class AccountDto
    {
        public int Id { get; set; }
        public string Name { get; set; } = string.Empty;
        public string Type { get; set; } = "cash";
        public string Currency { get; set; } = "EGP";
        public decimal Balance { get; set; }
        public decimal InitialBalance { get; set; }
        public string? InstitutionId { get; set; }
        public string? InstitutionNameAr { get; set; }
        public string? InstitutionNameEn { get; set; }
        public string? InstitutionLogoUrl { get; set; }
        public string? AccountNumber { get; set; }
        public int IconCode { get; set; }
        public bool IsMain { get; set; }
        public bool ExcludeFromTotal { get; set; }

        // SMS & Notifications
        public string? NotificationMethod { get; set; }
        public string? CardNumbersJson { get; set; }
        public bool ReceiveAtmWithdrawals { get; set; }

        // Credit Cards
        public decimal? CreditLimit { get; set; }
        public int? BillingDay { get; set; }
        public int? DueDay { get; set; }
        public decimal? MinPaymentPercentage { get; set; }
        public bool CreditBalanceConfirmed { get; set; } = true;
        public int? DefaultPaymentAccountId { get; set; }

        // E-Wallets
        public string? EWalletProvider { get; set; }
        public bool AutoAddInstapayFee { get; set; }

        // Metals (Gold / Silver)
        public string? MetalKarat { get; set; }
        public decimal? MetalWeightGrams { get; set; }
        public decimal? MetalPurchasePricePerGram { get; set; }
        public DateTime? MetalPurchaseDate { get; set; }
        public bool AutoUpdateMetalPrice { get; set; }
        public bool UseManualSellingPrice { get; set; }
        public decimal? ManualSellingPricePerGram { get; set; }
        public decimal? MetalCurrentValue { get; set; }
        public decimal? MetalTotalCostBasis { get; set; }
        public decimal? MetalUnrealizedPnL { get; set; }
        public DateTime? MetalPriceUpdatedAt { get; set; }
        public bool? MetalIsPriceLive { get; set; }

        // Investments
        public string? PropertyCategory { get; set; }
        public string? InvestmentPlatform { get; set; }
        public decimal? TotalInvestedAmount { get; set; }
        public decimal PendingCapitalAdjustment { get; set; }
        public decimal? PurchasePrice { get; set; }
        public bool HasExplicitPurchasePrice { get; set; }
        public DateTime? PurchaseDate { get; set; }
        public DateTime? LastValuationDate { get; set; }
        public decimal? AnnualYieldRate { get; set; }
        public bool AutoEstimateValue { get; set; }
        public decimal? EstimateRateYearly { get; set; }
        public string? EstimateDirection { get; set; }
        public string? ReminderFrequency { get; set; }

        // Savings Goal
        public decimal? TargetSavingsGoal { get; set; }
        public string? Note { get; set; }

        // Bank Certificates & Deposits
        public string? CertificatePayoutFrequency { get; set; }
        public int? CertificateDepositAccountId { get; set; }
        public bool CertificateAutoAddIncome { get; set; }
        public bool CertificateSubscriptionActive { get; set; }
        public DateTime? CertificateNextPayoutDate { get; set; }
        public DateTime? CertificateMaturityDate { get; set; }
        public bool CertificateMaturityAcknowledged { get; set; }
        public decimal LinkedCertificatesBalance { get; set; }
        public List<GoalLinkedCertificateDto> LinkedCertificates { get; set; } = new();

        // Investment Portfolios
        public decimal? PortfolioCashBalance { get; set; }
        public decimal? PortfolioPositionsValue { get; set; }
        public string? PortfolioValuationStatus { get; set; }
        public List<string>? PortfolioUnconvertedCurrencies { get; set; }

        // Lifecycle
        public string Status { get; set; } = "active";
        public DateTime? ArchivedAt { get; set; }
        public DateTime? SoldDate { get; set; }
        public decimal? SoldPrice { get; set; }

        public DateTime CreatedAt { get; set; }
    }

    public class CreateAccountDto
    {
        public string Name { get; set; } = string.Empty;
        public string Type { get; set; } = "cash";
        public string Currency { get; set; } = "EGP";
        public decimal Balance { get; set; }
        public string? InstitutionId { get; set; }
        public string? AccountNumber { get; set; }
        public int IconCode { get; set; }
        public bool IsMain { get; set; }
        public bool ExcludeFromTotal { get; set; }

        public string? NotificationMethod { get; set; }
        public string? CardNumbersJson { get; set; }
        public bool ReceiveAtmWithdrawals { get; set; }

        public decimal? CreditLimit { get; set; }
        public int? BillingDay { get; set; }
        public int? DueDay { get; set; }
        public decimal? MinPaymentPercentage { get; set; }
        public bool CreditBalanceConfirmed { get; set; } = true;
        public int? DefaultPaymentAccountId { get; set; }

        public string? EWalletProvider { get; set; }
        public bool AutoAddInstapayFee { get; set; }

        public string? MetalKarat { get; set; }
        public decimal? MetalWeightGrams { get; set; }
        public decimal? MetalPurchasePricePerGram { get; set; }
        public DateTime? MetalPurchaseDate { get; set; }
        public bool AutoUpdateMetalPrice { get; set; } = true;
        public bool UseManualSellingPrice { get; set; }
        public decimal? ManualSellingPricePerGram { get; set; }
        public int? InitialFinancialAccountId { get; set; }

        public string? PropertyCategory { get; set; }
        public string? InvestmentPlatform { get; set; }
        public decimal? TotalInvestedAmount { get; set; }
        public decimal PendingCapitalAdjustment { get; set; }
        public decimal? PurchasePrice { get; set; }
        public bool HasExplicitPurchasePrice { get; set; }
        public DateTime? PurchaseDate { get; set; }
        public DateTime? LastValuationDate { get; set; }
        public decimal? AnnualYieldRate { get; set; }
        public bool AutoEstimateValue { get; set; }
        public decimal? EstimateRateYearly { get; set; }
        public string? EstimateDirection { get; set; }
        public string? ReminderFrequency { get; set; }

        public decimal? TargetSavingsGoal { get; set; }
        public string? Note { get; set; }
        public decimal? ExchangeRate { get; set; }
    }

    public class UpdateAccountDto : CreateAccountDto
    {
    }

    public class GoalLinkedCertificateDto
    {
        public int CertificateAccountId { get; set; }
        public string CertificateName { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public decimal CertificatePrincipal { get; set; }
        public decimal EffectiveContribution { get; set; }
        public int SharedAcrossGoalsCount { get; set; } = 1;
        public bool IsMatured { get; set; }
    }

    public class TotalWealthSummaryDto
    {
        public decimal NetWorth { get; set; }
        public decimal TotalLiquidBalance { get; set; }
        public decimal TotalAssetsValue { get; set; }
        public decimal TotalDebtsAndCredit { get; set; }
        public string BaseCurrency { get; set; } = "EGP";
        public int AccountsCount { get; set; }
        public string ConversionStatus { get; set; } = "complete";
        public List<string> UnconvertedCurrencies { get; set; } = new();
    }

    public class WealthHistoryPointDto
    {
        public DateTime Date { get; set; }
        public decimal NetWorth { get; set; }
        public decimal TotalLiquidBalance { get; set; }
        public decimal TotalAssetsValue { get; set; }
        public decimal TotalDebtsAndCredit { get; set; }
        public bool IsPartial { get; set; }
        public string CoverageSource { get; set; } = "ledger";
        public List<string> UnconvertedCurrencies { get; set; } = new();
    }

    public class WealthHistoryDto
    {
        public string Range { get; set; } = "1M";
        public string BaseCurrency { get; set; } = "EGP";
        public DateTime? FromDate { get; set; }
        public DateTime? ToDate { get; set; }
        public bool HasHistory { get; set; }
        public bool IsPartialHistory { get; set; }
        public List<string> PartialReasonCodes { get; set; } = new();
        public List<string> UnconvertedCurrencies { get; set; } = new();
        public List<WealthHistoryPointDto> Points { get; set; } = new();
    }
}
