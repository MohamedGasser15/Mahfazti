using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class SplitMixedGoalWalletTransactions : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "SecondaryWalletTransactionId",
                table: "SavingsGoalTransactions",
                type: "int",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_SavingsGoalTransactions_SecondaryWalletTransactionId",
                table: "SavingsGoalTransactions",
                column: "SecondaryWalletTransactionId");

            migrationBuilder.AddForeignKey(
                name: "FK_SavingsGoalTransactions_WalletTransactions_SecondaryWalletTransactionId",
                table: "SavingsGoalTransactions",
                column: "SecondaryWalletTransactionId",
                principalTable: "WalletTransactions",
                principalColumn: "Id");

            // Correct mixed goal movements recorded before this migration. The old single
            // wallet row attributed the full amount to the legacy savings account.
            if (ActiveProvider == "Microsoft.EntityFrameworkCore.SqlServer")
            {
                migrationBuilder.Sql(@"
DECLARE @ledgerId int, @walletId int, @legacyId int;
DECLARE @newAmount decimal(18,2), @legacyAmount decimal(18,2), @totalAmount decimal(18,2);
DECLARE @destinationAmount decimal(18,2), @legacyDestination decimal(18,2), @secondId int;
DECLARE mixed_goal_rows CURSOR LOCAL FAST_FORWARD FOR
    SELECT t.Id, t.WalletTransactionId, g.LegacySavingsAccountId,
           t.FromNewContributedAmount, t.FromLegacyAccountAmount, t.Amount, w.DestinationAmount
    FROM SavingsGoalTransactions AS t
    JOIN SavingsGoals AS g ON g.Id = t.SavingsGoalId
    JOIN WalletTransactions AS w ON w.Id = t.WalletTransactionId
    WHERE t.Type IN ('withdraw', 'spend') AND t.FromNewContributedAmount > 0
      AND t.FromLegacyAccountAmount > 0 AND t.SecondaryWalletTransactionId IS NULL
      AND g.LegacySavingsAccountId IS NOT NULL AND w.AccountId = g.LegacySavingsAccountId
      AND w.Amount = t.Amount;
OPEN mixed_goal_rows;
FETCH NEXT FROM mixed_goal_rows INTO @ledgerId, @walletId, @legacyId,
    @newAmount, @legacyAmount, @totalAmount, @destinationAmount;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @legacyDestination = CASE WHEN @destinationAmount IS NULL THEN NULL
        ELSE ROUND(@destinationAmount * @legacyAmount / @totalAmount, 2) END;
    INSERT INTO WalletTransactions
        (UserId, AccountId, ToAccountId, Title, Description, Amount, Currency,
         ExchangeRate, DestinationAmount, Type, CategoryId, TransferFee,
         TransactionDate, ReceiptImageUrl, RecurringBillId, IsRecurring,
         RecurringInterval, RecurringEndDate, Tags, CreatedAt, UpdatedAt, IsDeleted)
    SELECT UserId, @legacyId, ToAccountId, Title, Description, @legacyAmount, Currency,
           ExchangeRate, @legacyDestination, Type, CategoryId, TransferFee,
           TransactionDate, ReceiptImageUrl, RecurringBillId, IsRecurring,
           RecurringInterval, RecurringEndDate, Tags, CreatedAt, UpdatedAt, IsDeleted
    FROM WalletTransactions WHERE Id = @walletId;
    SET @secondId = CONVERT(int, SCOPE_IDENTITY());
    UPDATE WalletTransactions SET AccountId = NULL, Amount = @newAmount,
        DestinationAmount = CASE WHEN @destinationAmount IS NULL THEN NULL
            ELSE @destinationAmount - @legacyDestination END
    WHERE Id = @walletId;
    UPDATE SavingsGoalTransactions SET SecondaryWalletTransactionId = @secondId
    WHERE Id = @ledgerId;
    FETCH NEXT FROM mixed_goal_rows INTO @ledgerId, @walletId, @legacyId,
        @newAmount, @legacyAmount, @totalAmount, @destinationAmount;
END;
CLOSE mixed_goal_rows;
DEALLOCATE mixed_goal_rows;");
            }
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            if (ActiveProvider == "Microsoft.EntityFrameworkCore.SqlServer")
            {
                migrationBuilder.Sql(@"
DECLARE @primaryId int, @secondaryId int;
DECLARE split_goal_rows CURSOR LOCAL FAST_FORWARD FOR
    SELECT WalletTransactionId, SecondaryWalletTransactionId
    FROM SavingsGoalTransactions
    WHERE SecondaryWalletTransactionId IS NOT NULL AND WalletTransactionId IS NOT NULL;
OPEN split_goal_rows;
FETCH NEXT FROM split_goal_rows INTO @primaryId, @secondaryId;
WHILE @@FETCH_STATUS = 0
BEGIN
    UPDATE p SET AccountId = s.AccountId, Amount = p.Amount + s.Amount,
        DestinationAmount = CASE WHEN p.DestinationAmount IS NULL THEN NULL
            ELSE p.DestinationAmount + COALESCE(s.DestinationAmount, 0) END
    FROM WalletTransactions AS p JOIN WalletTransactions AS s ON s.Id = @secondaryId
    WHERE p.Id = @primaryId;
    UPDATE SavingsGoalTransactions SET SecondaryWalletTransactionId = NULL
    WHERE WalletTransactionId = @primaryId AND SecondaryWalletTransactionId = @secondaryId;
    DELETE FROM WalletTransactions WHERE Id = @secondaryId;
    FETCH NEXT FROM split_goal_rows INTO @primaryId, @secondaryId;
END;
CLOSE split_goal_rows;
DEALLOCATE split_goal_rows;");
            }

            migrationBuilder.DropForeignKey(
                name: "FK_SavingsGoalTransactions_WalletTransactions_SecondaryWalletTransactionId",
                table: "SavingsGoalTransactions");

            migrationBuilder.DropIndex(
                name: "IX_SavingsGoalTransactions_SecondaryWalletTransactionId",
                table: "SavingsGoalTransactions");

            migrationBuilder.DropColumn(
                name: "SecondaryWalletTransactionId",
                table: "SavingsGoalTransactions");
        }
    }
}
