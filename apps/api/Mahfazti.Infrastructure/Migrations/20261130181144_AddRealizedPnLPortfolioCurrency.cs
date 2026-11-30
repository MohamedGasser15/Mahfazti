using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddRealizedPnLPortfolioCurrency : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<decimal>(
                name: "RealizedFxRateToPortfolio",
                table: "PortfolioTransactions",
                type: "decimal(18,6)",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "RealizedPnLInPortfolioCurrency",
                table: "PortfolioTransactions",
                type: "decimal(18,2)",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "HasCompleteRealizedPnLConversion",
                table: "PortfolioPositions",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<decimal>(
                name: "RealizedPnLInPortfolioCurrency",
                table: "PortfolioPositions",
                type: "decimal(18,2)",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "RealizedFxRateToPortfolio",
                table: "PortfolioTransactions");

            migrationBuilder.DropColumn(
                name: "RealizedPnLInPortfolioCurrency",
                table: "PortfolioTransactions");

            migrationBuilder.DropColumn(
                name: "HasCompleteRealizedPnLConversion",
                table: "PortfolioPositions");

            migrationBuilder.DropColumn(
                name: "RealizedPnLInPortfolioCurrency",
                table: "PortfolioPositions");
        }
    }
}
