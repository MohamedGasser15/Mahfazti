using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddIsInitialFundingToAssetTx : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "IsInitialFunding",
                table: "AccountAssetTransactions",
                type: "bit",
                nullable: false,
                defaultValue: false);

            // Backfill IsInitialFunding = 1 only for genuine legacy creation-funding transactions
            // (never blindly marking the first TopUp/AddCapital when the origin is ambiguous).
            migrationBuilder.Sql(@"
UPDATE tx
SET tx.IsInitialFunding = 1
FROM AccountAssetTransactions tx
INNER JOIN Accounts a ON a.Id = tx.AccountId AND a.IsDeleted = 0
INNER JOIN WalletTransactions wt ON wt.Id = tx.LinkedWalletTransactionId AND wt.IsDeleted = 0
WHERE tx.IsDeleted = 0
  AND tx.IsInitialFunding = 0
  AND tx.OldValue IS NULL
  AND tx.Type IN (N'TopUp', N'AddCapital', N'Buy')
  AND tx.FinancialAccountId IS NOT NULL
  AND tx.LinkedWalletTransactionId IS NOT NULL
  AND wt.AccountId = tx.FinancialAccountId
  AND wt.Type = N'Withdrawal'
  AND (
      wt.Tags LIKE N'%asset_id:' + CAST(a.Id AS NVARCHAR(20)) + N'%'
      OR wt.Tags LIKE N'%asset_transfer%'
      OR wt.Tags LIKE N'%asset_capital%'
      OR wt.Tags LIKE N'%asset_purchase%'
  )
  AND a.PurchasePrice IS NOT NULL
  AND a.PurchasePrice > 0
  AND ABS(tx.Amount - a.PurchasePrice) < 0.01
  AND ABS(DATEDIFF(SECOND, a.CreatedAt, tx.CreatedAt)) <= 60
  AND NOT EXISTS (
      SELECT 1
      FROM AccountAssetTransactions prev
      WHERE prev.AccountId = a.Id
        AND prev.IsDeleted = 0
        AND prev.Id < tx.Id
        AND prev.Type IN (N'TopUp', N'AddCapital', N'Buy', N'Valuation')
  );

UPDATE a
SET a.HasExplicitPurchasePrice = 1
FROM Accounts a
WHERE a.IsDeleted = 0
  AND a.HasExplicitPurchasePrice = 0
  AND a.PurchasePrice IS NOT NULL
  AND a.PurchasePrice > 0
  AND EXISTS (
      SELECT 1
      FROM AccountAssetTransactions tx
      WHERE tx.AccountId = a.Id
        AND tx.IsDeleted = 0
        AND tx.IsInitialFunding = 1
  );");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "IsInitialFunding",
                table: "AccountAssetTransactions");
        }
    }
}
