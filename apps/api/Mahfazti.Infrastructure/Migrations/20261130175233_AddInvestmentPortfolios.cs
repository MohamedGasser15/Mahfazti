using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddInvestmentPortfolios : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "PortfolioPositions",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(max)", nullable: false),
                    PortfolioAccountId = table.Column<int>(type: "int", nullable: false),
                    Symbol = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    Name = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                    ExternalId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                    AssetClass = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    Market = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    Currency = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    Quantity = table.Column<decimal>(type: "decimal(18,8)", nullable: false),
                    IsQuantityEstimated = table.Column<bool>(type: "bit", nullable: false),
                    AverageCostPerUnit = table.Column<decimal>(type: "decimal(18,6)", nullable: true),
                    HasKnownCostBasis = table.Column<bool>(type: "bit", nullable: false),
                    CurrentPrice = table.Column<decimal>(type: "decimal(18,6)", nullable: true),
                    ManualMarketValue = table.Column<decimal>(type: "decimal(18,2)", nullable: true),
                    PriceStatus = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    PriceSource = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: true),
                    PriceUpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: true),
                    RealizedPnL = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    IsDeleted = table.Column<bool>(type: "bit", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_PortfolioPositions", x => x.Id);
                    table.ForeignKey(
                        name: "FK_PortfolioPositions_Accounts_PortfolioAccountId",
                        column: x => x.PortfolioAccountId,
                        principalTable: "Accounts",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "PortfolioTransactions",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(max)", nullable: false),
                    PortfolioAccountId = table.Column<int>(type: "int", nullable: false),
                    PositionId = table.Column<int>(type: "int", nullable: true),
                    Type = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    Quantity = table.Column<decimal>(type: "decimal(18,8)", nullable: true),
                    UnitPrice = table.Column<decimal>(type: "decimal(18,6)", nullable: true),
                    GrossAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    FeeAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    Currency = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    FundingAccountId = table.Column<int>(type: "int", nullable: true),
                    UsesPortfolioCash = table.Column<bool>(type: "bit", nullable: false),
                    FundingAccountAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: true),
                    FundingAccountCurrency = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: true),
                    ExecutionExchangeRate = table.Column<decimal>(type: "decimal(18,6)", nullable: false),
                    RealizedPnL = table.Column<decimal>(type: "decimal(18,2)", nullable: true),
                    WalletTransactionId = table.Column<int>(type: "int", nullable: true),
                    TransactionDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    Note = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    IsDeleted = table.Column<bool>(type: "bit", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_PortfolioTransactions", x => x.Id);
                    table.ForeignKey(
                        name: "FK_PortfolioTransactions_Accounts_FundingAccountId",
                        column: x => x.FundingAccountId,
                        principalTable: "Accounts",
                        principalColumn: "Id");
                    table.ForeignKey(
                        name: "FK_PortfolioTransactions_Accounts_PortfolioAccountId",
                        column: x => x.PortfolioAccountId,
                        principalTable: "Accounts",
                        principalColumn: "Id");
                    table.ForeignKey(
                        name: "FK_PortfolioTransactions_PortfolioPositions_PositionId",
                        column: x => x.PositionId,
                        principalTable: "PortfolioPositions",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_PortfolioTransactions_WalletTransactions_WalletTransactionId",
                        column: x => x.WalletTransactionId,
                        principalTable: "WalletTransactions",
                        principalColumn: "Id");
                });

            migrationBuilder.CreateIndex(
                name: "IX_PortfolioPositions_PortfolioAccountId_Symbol",
                table: "PortfolioPositions",
                columns: new[] { "PortfolioAccountId", "Symbol" });

            migrationBuilder.CreateIndex(
                name: "IX_PortfolioTransactions_FundingAccountId",
                table: "PortfolioTransactions",
                column: "FundingAccountId");

            migrationBuilder.CreateIndex(
                name: "IX_PortfolioTransactions_PortfolioAccountId",
                table: "PortfolioTransactions",
                column: "PortfolioAccountId");

            migrationBuilder.CreateIndex(
                name: "IX_PortfolioTransactions_PositionId",
                table: "PortfolioTransactions",
                column: "PositionId");

            migrationBuilder.CreateIndex(
                name: "IX_PortfolioTransactions_WalletTransactionId",
                table: "PortfolioTransactions",
                column: "WalletTransactionId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "PortfolioTransactions");

            migrationBuilder.DropTable(
                name: "PortfolioPositions");
        }
    }
}
