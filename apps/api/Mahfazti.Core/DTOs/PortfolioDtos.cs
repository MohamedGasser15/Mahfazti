using System;
using System.Collections.Generic;

namespace Mahfazti.Core.DTOs
{
    public class MarketAssetSearchItemDto
    {
        public string Symbol { get; set; } = string.Empty;
        public string Name { get; set; } = string.Empty;
        public string? ExternalId { get; set; }
        public string AssetClass { get; set; } = "stock"; // stock, etf, crypto
        public string Market { get; set; } = "EGX"; // EGX, US, CRYPTO, OTHER
        public string Currency { get; set; } = "EGP";
        public decimal? Price { get; set; }
        public decimal? DisplayPrice { get; set; }
        public string? DisplayCurrency { get; set; }
        public string PriceStatus { get; set; } = "unavailable"; // live, last_close, cached, manual, unavailable
        public string? PriceSource { get; set; }
        public DateTime? PriceUpdatedAt { get; set; }
        public string? Note { get; set; }
        public string? LogoUrl { get; set; }
    }

    public class MarketQuoteDto
    {
        public string Symbol { get; set; } = string.Empty;
        public string Market { get; set; } = "EGX";
        public string Currency { get; set; } = "EGP";
        public decimal? Price { get; set; }
        public string PriceStatus { get; set; } = "unavailable";
        public string? PriceSource { get; set; }
        public DateTime? PriceUpdatedAt { get; set; }
        public bool HistoricalSupported { get; set; } = false;
        public string? Note { get; set; }
    }

    public class MarketPricePointDto
    {
        public DateTime Timestamp { get; set; }
        public decimal Price { get; set; }
        public string Source { get; set; } = "manual_valuation";
    }

    public class CreatePortfolioRequest
    {
        public string Name { get; set; } = string.Empty;
        public string BrokerPlatform { get; set; } = "Thndr"; // Thndr, EFG Hermes, Binance, Coinbase, Other
        public string Currency { get; set; } = "EGP";
        public decimal InitialCash { get; set; } = 0m;
        public int? FundingAccountId { get; set; }
        public decimal? FundingAccountAmount { get; set; }
        public decimal? ExecutionExchangeRate { get; set; }
        public bool ExcludeFromTotal { get; set; } = false;
    }

    public class PortfolioPositionDto
    {
        public int Id { get; set; }
        public int PortfolioAccountId { get; set; }
        public string Symbol { get; set; } = string.Empty;
        public string Name { get; set; } = string.Empty;
        public string? ExternalId { get; set; }
        public string AssetClass { get; set; } = "stock";
        public string Market { get; set; } = "EGX";
        public string Currency { get; set; } = "EGP";
        public decimal Quantity { get; set; }
        public bool IsQuantityEstimated { get; set; }
        public bool IsQuantityUnknown { get; set; }
        public bool IsQuantityConfirmed { get; set; } = true;
        public decimal? AverageCostPerUnit { get; set; }
        public bool HasKnownCostBasis { get; set; }
        public decimal? CurrentPrice { get; set; }
        public DateTime? MarketPriceUpdatedAt { get; set; }
        public decimal? ManualMarketValue { get; set; }
        public decimal? ManualUnitPrice { get; set; }
        public DateTime? ManualValuationUpdatedAt { get; set; }
        public decimal? UserReportedChange { get; set; }
        public string ActivePriceSourceType { get; set; } = "unavailable"; // market, manual, cost_basis, unavailable
        public decimal MarketValue { get; set; }
        public decimal? ConvertedMarketValue { get; set; }
        public decimal? TotalCostBasis { get; set; }
        public decimal? ConvertedCostBasis { get; set; }
        public decimal? FxRateToPortfolio { get; set; }
        public string? FxSource { get; set; }
        public DateTime? FxUpdatedAt { get; set; }
        public bool IsConvertedToPortfolioCurrency { get; set; } = true;
        public decimal? UnrealizedPnL { get; set; }
        public decimal? UnrealizedPnLPercent { get; set; }
        public decimal RealizedPnL { get; set; }
        public decimal? RealizedPnLInPortfolioCurrency { get; set; }
        public bool HasCompleteRealizedPnLConversion { get; set; } = true;
        public bool HasUnknownCostRealizedPnL { get; set; } = false;
        public string PriceStatus { get; set; } = "unavailable";
        public string? PriceSource { get; set; }
        public DateTime? PriceUpdatedAt { get; set; }
    }

    public class PortfolioTransactionDto
    {
        public int Id { get; set; }
        public int PortfolioAccountId { get; set; }
        public int? PositionId { get; set; }
        public string? Symbol { get; set; }
        public string? PositionName { get; set; }
        public string Type { get; set; } = string.Empty; // TopUp, Withdraw, Buy, Sell, OpeningHolding, Valuation
        public string SettlementMode { get; set; } = "portfolio_cash"; // portfolio_cash, liquid_account, already_owned, opening_cash, valuation_only
        public bool HasHistoricalFxRate { get; set; } = true;
        public bool IsLocked { get; set; } = false;
        public decimal? Quantity { get; set; }
        public decimal? UnitPrice { get; set; }
        public decimal GrossAmount { get; set; }
        public decimal FeeAmount { get; set; }
        public string Currency { get; set; } = "EGP";
        public int? FundingAccountId { get; set; }
        public string? FundingAccountName { get; set; }
        public bool UsesPortfolioCash { get; set; }
        public decimal? FundingAccountAmount { get; set; }
        public string? FundingAccountCurrency { get; set; }
        public decimal ExecutionExchangeRate { get; set; }
        public decimal? RealizedPnL { get; set; }
        public decimal? RealizedPnLInPortfolioCurrency { get; set; }
        public decimal? RealizedFxRateToPortfolio { get; set; }
        public DateTime TransactionDate { get; set; }
        public string? Note { get; set; }
    }

    public class PortfolioSummaryDto
    {
        public int AccountId { get; set; }
        public string Name { get; set; } = string.Empty;
        public string BrokerPlatform { get; set; } = "Other";
        public string Currency { get; set; } = "EGP";
        public decimal CashBalance { get; set; }
        public decimal PositionsMarketValue { get; set; }
        public decimal TotalValue { get; set; }
        public decimal KnownTotalValue { get; set; }
        public decimal? WorthNow { get; set; }
        public decimal PutIn { get; set; }
        public decimal TookOut { get; set; }
        public decimal OpeningValue { get; set; }
        public decimal? SimpleReturn { get; set; }
        public decimal? SimpleReturnPercent { get; set; }
        public string? ReturnIncompleteReason { get; set; }
        public string Status { get; set; } = "active"; // active, archived, closed, written_off
        public bool IsReadOnly { get; set; } = false;
        public decimal? TotalCostBasis { get; set; }
        public bool HasFullCostBasis { get; set; }
        public decimal? UnrealizedPnL { get; set; }
        public decimal? UnrealizedPnLPercent { get; set; }
        public decimal? RealizedPnL { get; set; }
        public decimal? KnownRealizedPnL { get; set; }
        public string RealizedPnLStatus { get; set; } = "complete"; // complete, partial
        public string? RealizedPnLIncompleteReason { get; set; } // unknown_cost, missing_fx, unknown_cost_and_missing_fx
        public List<string> UnconvertedRealizedCurrencies { get; set; } = new();
        public List<string> UnknownCostRealizedSymbols { get; set; } = new();
        public int PositionCount { get; set; }
        public bool ExcludeFromTotal { get; set; }
        public string ValuationStatus { get; set; } = "complete"; // complete, partial
        public List<string> UnconvertedCurrencies { get; set; } = new();
        public List<string> UnpricedSymbols { get; set; } = new();
        public List<PortfolioPositionDto> Positions { get; set; } = new();
        public List<PortfolioChartPointDto> ChartSeries { get; set; } = new();
        public List<PortfolioChartTradeMarkerDto> TradeMarkers { get; set; } = new();
    }

    public class PortfolioChartPointDto
    {
        public DateTime Date { get; set; }
        public decimal? Value { get; set; }
        public string PointType { get; set; } = "gap"; // market, user_valuation, carried, gap
        public int? CarriedDays { get; set; }
        public string? Note { get; set; }
    }

    public class PortfolioChartTradeMarkerDto
    {
        public DateTime Date { get; set; }
        public string Type { get; set; } = string.Empty;
        public string? Symbol { get; set; }
        public decimal AmountInPortfolioCurrency { get; set; }
    }

    public class PortfolioDetailsDto
    {
        public PortfolioSummaryDto Summary { get; set; } = new();
        public List<PortfolioTransactionDto> Transactions { get; set; } = new();
    }

    public class PortfolioCashTransferRequest
    {
        public decimal Amount { get; set; }
        public int FundingAccountId { get; set; }
        public decimal? FundingAccountAmount { get; set; }
        public decimal? ExecutionExchangeRate { get; set; }
        public DateTime? TransactionDate { get; set; }
        public string? Note { get; set; }
    }

    public class PortfolioTradeRequest
    {
        public int? PositionId { get; set; }
        public string Symbol { get; set; } = string.Empty;
        public string Name { get; set; } = string.Empty;
        public string? ExternalId { get; set; }
        public string AssetClass { get; set; } = "stock"; // stock, etf, crypto
        public string Market { get; set; } = "EGX"; // EGX, US, CRYPTO, OTHER
        public string Currency { get; set; } = "EGP";
        public string EntryMode { get; set; } = "quantity_price"; // quantity_price, current_value
        public decimal? Quantity { get; set; }
        public decimal? UnitPrice { get; set; }
        public decimal? TotalValue { get; set; }
        public decimal FeeAmount { get; set; } = 0m;
        public bool ConfirmEstimatedQuantity { get; set; } = false;
        public string SettlementMode { get; set; } = "portfolio_cash"; // portfolio_cash, liquid_account, already_owned
        public int? FundingAccountId { get; set; }
        public decimal? FundingAccountAmount { get; set; }
        public decimal? ExecutionExchangeRate { get; set; }
        public DateTime? TransactionDate { get; set; }
        public string? Note { get; set; }
        public decimal? UserReportedChange { get; set; }
        public bool? HasHistoricalFxRate { get; set; }
    }

    public class UpdatePortfolioTransactionRequest
    {
        public decimal? Quantity { get; set; }
        public decimal? UnitPrice { get; set; }
        public decimal? GrossAmount { get; set; }
        public decimal? FeeAmount { get; set; }
        public decimal? FundingAccountAmount { get; set; }
        public decimal? ExecutionExchangeRate { get; set; }
        public bool? HasHistoricalFxRate { get; set; }
        public DateTime? TransactionDate { get; set; }
        public string? Note { get; set; }
    }

    public class ConfirmPositionQuantityRequest
    {
        public decimal Quantity { get; set; }
        public bool IsConfirmed { get; set; } = true;
    }

    public class ClosePortfolioRequest
    {
        public string Mode { get; set; } = "archive"; // archive, unarchive, close, write_off
    }

    public class UpdatePositionValuationRequest
    {
        public decimal? CurrentPrice { get; set; }
        public decimal? ManualMarketValue { get; set; }
        public string? PriceStatus { get; set; }
        public DateTime? RecordedAt { get; set; }
        public string? Note { get; set; }
    }

    public class PortfolioMigrationResultDto
    {
        public int MigratedCount { get; set; }
        public int SkippedCount { get; set; }
        public List<string> Details { get; set; } = new();
    }
}
