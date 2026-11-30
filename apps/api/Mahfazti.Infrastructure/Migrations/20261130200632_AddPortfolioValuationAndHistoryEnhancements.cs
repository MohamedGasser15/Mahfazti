using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddPortfolioValuationAndHistoryEnhancements : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "HasHistoricalFxRate",
                table: "PortfolioTransactions",
                type: "bit",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<string>(
                name: "SettlementMode",
                table: "PortfolioTransactions",
                type: "nvarchar(30)",
                maxLength: 30,
                nullable: false,
                defaultValue: "portfolio_cash");

            migrationBuilder.AddColumn<bool>(
                name: "IsQuantityConfirmed",
                table: "PortfolioPositions",
                type: "bit",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsQuantityUnknown",
                table: "PortfolioPositions",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<decimal>(
                name: "ManualUnitPrice",
                table: "PortfolioPositions",
                type: "decimal(18,6)",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "ManualValuationUpdatedAt",
                table: "PortfolioPositions",
                type: "datetime2",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "MarketPriceUpdatedAt",
                table: "PortfolioPositions",
                type: "datetime2",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "UserReportedChange",
                table: "PortfolioPositions",
                type: "decimal(18,2)",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "DailyExchangeRateHistories",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    CurrencyCode = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    ExchangeRateToEgp = table.Column<decimal>(type: "decimal(18,6)", nullable: false),
                    RateDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    Source = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_DailyExchangeRateHistories", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_DailyExchangeRateHistories_CurrencyCode_RateDate",
                table: "DailyExchangeRateHistories",
                columns: new[] { "CurrencyCode", "RateDate" },
                unique: true);

            // Safe backfill for SettlementMode on existing PortfolioTransactions
            migrationBuilder.Sql(@"
                UPDATE PortfolioTransactions
                SET SettlementMode = CASE
                    WHEN Type = 'TopUp' AND FundingAccountId IS NOT NULL THEN 'liquid_account'
                    WHEN Type = 'TopUp' AND FundingAccountId IS NULL THEN 'opening_cash'
                    WHEN Type = 'Withdraw' THEN 'liquid_account'
                    WHEN Type = 'Buy' AND UsesPortfolioCash = 1 THEN 'portfolio_cash'
                    WHEN Type = 'Buy' AND UsesPortfolioCash = 0 AND FundingAccountId IS NOT NULL THEN 'liquid_account'
                    WHEN Type = 'Buy' AND UsesPortfolioCash = 0 AND FundingAccountId IS NULL THEN 'already_owned'
                    WHEN Type = 'Sell' AND UsesPortfolioCash = 1 THEN 'portfolio_cash'
                    WHEN Type = 'Sell' AND UsesPortfolioCash = 0 AND FundingAccountId IS NOT NULL THEN 'liquid_account'
                    WHEN Type = 'Valuation' THEN 'valuation_only'
                    WHEN Type = 'OpeningHolding' THEN 'already_owned'
                    ELSE 'portfolio_cash'
                END;
            ");

            // Mark legacy Qty=1 unknown-cost manual/unavailable positions for user confirmation without guessing
            migrationBuilder.Sql(@"
                UPDATE PortfolioPositions
                SET IsQuantityConfirmed = 0
                WHERE Quantity = 1
                  AND HasKnownCostBasis = 0
                  AND PriceStatus IN ('manual', 'unavailable');
            ");

            // Backfill MarketPriceUpdatedAt and ManualUnitPrice / ManualValuationUpdatedAt
            migrationBuilder.Sql(@"
                UPDATE PortfolioPositions
                SET MarketPriceUpdatedAt = COALESCE(PriceUpdatedAt, UpdatedAt)
                WHERE CurrentPrice IS NOT NULL
                  AND PriceStatus IN ('live', 'last_close', 'cached');
            ");

            migrationBuilder.Sql(@"
                UPDATE PortfolioPositions
                SET ManualUnitPrice = ROUND(ManualMarketValue / Quantity, 6),
                    ManualValuationUpdatedAt = COALESCE(PriceUpdatedAt, UpdatedAt)
                WHERE ManualMarketValue IS NOT NULL
                  AND Quantity > 0
                  AND PriceStatus = 'manual';
            ");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "DailyExchangeRateHistories");

            migrationBuilder.DropColumn(
                name: "HasHistoricalFxRate",
                table: "PortfolioTransactions");

            migrationBuilder.DropColumn(
                name: "SettlementMode",
                table: "PortfolioTransactions");

            migrationBuilder.DropColumn(
                name: "IsQuantityConfirmed",
                table: "PortfolioPositions");

            migrationBuilder.DropColumn(
                name: "IsQuantityUnknown",
                table: "PortfolioPositions");

            migrationBuilder.DropColumn(
                name: "ManualUnitPrice",
                table: "PortfolioPositions");

            migrationBuilder.DropColumn(
                name: "ManualValuationUpdatedAt",
                table: "PortfolioPositions");

            migrationBuilder.DropColumn(
                name: "MarketPriceUpdatedAt",
                table: "PortfolioPositions");

            migrationBuilder.DropColumn(
                name: "UserReportedChange",
                table: "PortfolioPositions");
        }
    }
}
