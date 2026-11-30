using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class ReconcileLegacyAssetCapitalBalances : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Older capital transfers changed PendingCapitalAdjustment but left the
            // displayed asset balance unchanged. Move that already-counted value
            // into Balance so Home, details, and net worth agree. Only accounts
            // with a nonzero pending amount need reconciliation.
            migrationBuilder.Sql(@"
                UPDATE t
                SET t.AdjustsMarketValue = 1
                FROM AccountAssetTransactions AS t
                INNER JOIN Accounts AS a ON a.Id = t.AccountId
                WHERE LOWER(ISNULL(a.PropertyCategory, '')) IN
                    ('car', 'apartment', 'business', 'other', 'somethingelse')
                  AND a.PendingCapitalAdjustment <> 0
                  AND t.IsDeleted = 0
                  AND t.IsInitialFunding = 0
                  AND t.AdjustsMarketValue = 0
                  AND t.LinkedAssetTransactionId IS NULL
                  AND LOWER(t.Type) IN ('addcapital', 'withdrawcapital');

                UPDATE a
                SET a.Balance = CASE
                        WHEN a.Balance + a.PendingCapitalAdjustment < 0 THEN 0
                        ELSE a.Balance + a.PendingCapitalAdjustment
                    END,
                    a.PendingCapitalAdjustment = 0
                FROM Accounts AS a
                WHERE LOWER(ISNULL(a.PropertyCategory, '')) IN
                    ('car', 'apartment', 'business', 'other', 'somethingelse')
                  AND a.PendingCapitalAdjustment <> 0;
            ");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            // The old displayed balance cannot be reconstructed safely once
            // later valuations or capital transfers have been recorded.
        }
    }
}
