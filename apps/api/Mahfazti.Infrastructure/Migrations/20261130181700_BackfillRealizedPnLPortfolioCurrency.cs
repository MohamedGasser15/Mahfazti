using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class BackfillRealizedPnLPortfolioCurrency : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "HasUnknownCostRealizedPnL",
                table: "PortfolioPositions",
                type: "bit",
                nullable: false,
                defaultValue: false);

            // 1. Backfill RealizedFxRateToPortfolio on active Sell transactions where missing (never guessing market FX)
            migrationBuilder.Sql(@"
                UPDATE t
                SET t.RealizedFxRateToPortfolio = CASE
                    WHEN UPPER(t.Currency) = UPPER(a.Currency) THEN 1.0
                    WHEN (t.UsesPortfolioCash = 1 OR UPPER(ISNULL(t.FundingAccountCurrency, '')) = UPPER(a.Currency))
                         AND t.FundingAccountAmount IS NOT NULL AND t.FundingAccountAmount > 0
                         AND (t.GrossAmount - t.FeeAmount) > 0
                        THEN ROUND(t.FundingAccountAmount / (t.GrossAmount - t.FeeAmount), 6)
                    WHEN (t.UsesPortfolioCash = 1 OR UPPER(ISNULL(t.FundingAccountCurrency, '')) = UPPER(a.Currency))
                         AND t.ExecutionExchangeRate > 0
                        THEN ROUND(1.0 / t.ExecutionExchangeRate, 6)
                    ELSE NULL
                END
                FROM PortfolioTransactions t
                INNER JOIN Accounts a ON a.Id = t.PortfolioAccountId
                WHERE t.IsDeleted = 0 AND t.Type = 'Sell' AND t.RealizedFxRateToPortfolio IS NULL;

                UPDATE t
                SET t.RealizedPnLInPortfolioCurrency = ROUND(t.RealizedPnL * t.RealizedFxRateToPortfolio, 2)
                FROM PortfolioTransactions t
                WHERE t.IsDeleted = 0 AND t.Type = 'Sell'
                  AND t.RealizedPnL IS NOT NULL
                  AND t.RealizedFxRateToPortfolio IS NOT NULL
                  AND t.RealizedPnLInPortfolioCurrency IS NULL;
            ");

            // 2. Positions with NO active Sell transactions -> complete with 0
            migrationBuilder.Sql(@"
                UPDATE p
                SET p.RealizedPnL = 0,
                    p.RealizedPnLInPortfolioCurrency = 0,
                    p.HasCompleteRealizedPnLConversion = 1,
                    p.HasUnknownCostRealizedPnL = 0
                FROM PortfolioPositions p
                WHERE NOT EXISTS (
                    SELECT 1 FROM PortfolioTransactions t
                    WHERE t.PositionId = p.Id AND t.IsDeleted = 0 AND t.Type = 'Sell'
                );
            ");

            // 3. Positions WITH active Sell transactions -> compute flags & converted sum safely
            migrationBuilder.Sql(@"
                UPDATE p
                SET p.HasUnknownCostRealizedPnL = CASE
                        WHEN EXISTS (
                            SELECT 1 FROM PortfolioTransactions t
                            WHERE t.PositionId = p.Id AND t.IsDeleted = 0 AND t.Type = 'Sell' AND t.RealizedPnL IS NULL
                        ) THEN 1 ELSE 0 END,
                    p.HasCompleteRealizedPnLConversion = CASE
                        WHEN EXISTS (
                            SELECT 1 FROM PortfolioTransactions t
                            WHERE t.PositionId = p.Id AND t.IsDeleted = 0 AND t.Type = 'Sell'
                              AND t.RealizedPnL IS NOT NULL AND t.RealizedPnLInPortfolioCurrency IS NULL
                        ) THEN 0 ELSE 1 END,
                    p.RealizedPnLInPortfolioCurrency = CASE
                        WHEN EXISTS (
                            SELECT 1 FROM PortfolioTransactions t
                            WHERE t.PositionId = p.Id AND t.IsDeleted = 0 AND t.Type = 'Sell'
                              AND (t.RealizedPnL IS NULL OR t.RealizedPnLInPortfolioCurrency IS NULL)
                        ) THEN NULL
                        ELSE (
                            SELECT ISNULL(SUM(t.RealizedPnLInPortfolioCurrency), 0)
                            FROM PortfolioTransactions t
                            WHERE t.PositionId = p.Id AND t.IsDeleted = 0 AND t.Type = 'Sell'
                        ) END
                FROM PortfolioPositions p
                WHERE EXISTS (
                    SELECT 1 FROM PortfolioTransactions t
                    WHERE t.PositionId = p.Id AND t.IsDeleted = 0 AND t.Type = 'Sell'
                );
            ");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "HasUnknownCostRealizedPnL",
                table: "PortfolioPositions");
        }
    }
}
