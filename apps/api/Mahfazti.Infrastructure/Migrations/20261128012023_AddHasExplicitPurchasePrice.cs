using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddHasExplicitPurchasePrice : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "HasExplicitPurchasePrice",
                table: "Accounts",
                type: "bit",
                nullable: false,
                defaultValue: false);

            // Backfill HasExplicitPurchasePrice = 1 only for accounts with reliable proof of an explicit
            // purchase cost (avoiding legacy rows where Balance/estimated value was copied into PurchasePrice).
            migrationBuilder.Sql(@"
UPDATE a
SET a.HasExplicitPurchasePrice = 1
FROM Accounts a
WHERE a.IsDeleted = 0
  AND a.PurchasePrice IS NOT NULL
  AND a.PurchasePrice > 0
  AND NOT EXISTS (
      SELECT 1
      FROM AccountAssetTransactions est
      WHERE est.AccountId = a.Id
        AND est.IsDeleted = 0
        AND est.Type = N'Valuation'
        AND est.Notes LIKE N'%قيمة تقديرية%'
  )
  AND (
      EXISTS (
          SELECT 1
          FROM AccountAssetTransactions tx
          INNER JOIN WalletTransactions wt ON wt.Id = tx.LinkedWalletTransactionId AND wt.IsDeleted = 0
          WHERE tx.AccountId = a.Id
            AND tx.IsDeleted = 0
            AND tx.OldValue IS NULL
            AND tx.Type IN (N'TopUp', N'AddCapital', N'Buy')
            AND tx.FinancialAccountId IS NOT NULL
            AND tx.LinkedWalletTransactionId IS NOT NULL
            AND wt.AccountId = tx.FinancialAccountId
            AND wt.Type = N'Withdrawal'
            AND ABS(tx.Amount - a.PurchasePrice) < 0.01
            AND ABS(DATEDIFF(SECOND, a.CreatedAt, tx.CreatedAt)) <= 60
      )
      OR (a.PurchaseDate IS NOT NULL AND ABS(a.PurchasePrice - a.InitialBalance) >= 0.01)
      OR EXISTS (
          SELECT 1
          FROM AccountAssetTransactions val
          WHERE val.AccountId = a.Id
            AND val.IsDeleted = 0
            AND val.Type = N'Valuation'
            AND val.Notes LIKE N'%بتكلفة شراء مسجلة%'
      )
  );");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "HasExplicitPurchasePrice",
                table: "Accounts");
        }
    }
}
