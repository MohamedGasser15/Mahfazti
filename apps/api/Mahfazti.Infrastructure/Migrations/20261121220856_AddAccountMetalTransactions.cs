using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddAccountMetalTransactions : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<decimal>(
                name: "ManualSellingPricePerGram",
                table: "Accounts",
                type: "decimal(18,2)",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "UseManualSellingPrice",
                table: "Accounts",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.CreateTable(
                name: "AccountMetalTransactions",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    AccountId = table.Column<int>(type: "int", nullable: false),
                    UserId = table.Column<string>(type: "nvarchar(max)", nullable: false),
                    Type = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    Karat = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    WeightGrams = table.Column<decimal>(type: "decimal(18,3)", nullable: false),
                    PricePerGram = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    TotalAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    Currency = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    ExchangeRateToAccountCurrency = table.Column<decimal>(type: "decimal(18,4)", nullable: false),
                    FinancialAccountId = table.Column<int>(type: "int", nullable: true),
                    LinkedWalletTransactionId = table.Column<int>(type: "int", nullable: true),
                    TransactionDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    Notes = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: true),
                    IsDeleted = table.Column<bool>(type: "bit", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AccountMetalTransactions", x => x.Id);
                    table.ForeignKey(
                        name: "FK_AccountMetalTransactions_Accounts_AccountId",
                        column: x => x.AccountId,
                        principalTable: "Accounts",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_AccountMetalTransactions_Accounts_FinancialAccountId",
                        column: x => x.FinancialAccountId,
                        principalTable: "Accounts",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_AccountMetalTransactions_WalletTransactions_LinkedWalletTransactionId",
                        column: x => x.LinkedWalletTransactionId,
                        principalTable: "WalletTransactions",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateIndex(
                name: "IX_AccountMetalTransactions_AccountId",
                table: "AccountMetalTransactions",
                column: "AccountId");

            migrationBuilder.CreateIndex(
                name: "IX_AccountMetalTransactions_FinancialAccountId",
                table: "AccountMetalTransactions",
                column: "FinancialAccountId");

            migrationBuilder.CreateIndex(
                name: "IX_AccountMetalTransactions_LinkedWalletTransactionId",
                table: "AccountMetalTransactions",
                column: "LinkedWalletTransactionId");

            // Data migration for existing legacy gold & silver accounts
            migrationBuilder.Sql(@"
                INSERT INTO [AccountMetalTransactions] (
                    [AccountId],
                    [UserId],
                    [Type],
                    [Karat],
                    [WeightGrams],
                    [PricePerGram],
                    [TotalAmount],
                    [Currency],
                    [ExchangeRateToAccountCurrency],
                    [FinancialAccountId],
                    [LinkedWalletTransactionId],
                    [TransactionDate],
                    [Notes],
                    [CreatedAt],
                    [IsDeleted]
                )
                SELECT 
                    a.[Id],
                    a.[UserId],
                    'Buy',
                    COALESCE(a.[MetalKarat], CASE WHEN LOWER(a.[Type]) = 'gold' THEN '21' ELSE '925' END),
                    a.[MetalWeightGrams],
                    COALESCE(a.[MetalPurchasePricePerGram], 0.0),
                    COALESCE(a.[MetalWeightGrams] * a.[MetalPurchasePricePerGram], 0.0),
                    COALESCE(a.[Currency], 'EGP'),
                    1.0,
                    NULL,
                    NULL,
                    COALESCE(a.[MetalPurchaseDate], a.[CreatedAt]),
                    N'رصيد افتتاحي مرحّل من الحساب القديم / Legacy migrated balance',
                    GETUTCDATE(),
                    0
                FROM [Accounts] a
                WHERE (LOWER(a.[Type]) = 'gold' OR LOWER(a.[Type]) = 'silver')
                  AND a.[MetalWeightGrams] IS NOT NULL
                  AND a.[MetalWeightGrams] > 0
                  AND a.[IsDeleted] = 0;
            ");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "AccountMetalTransactions");

            migrationBuilder.DropColumn(
                name: "ManualSellingPricePerGram",
                table: "Accounts");

            migrationBuilder.DropColumn(
                name: "UseManualSellingPrice",
                table: "Accounts");
        }
    }
}
