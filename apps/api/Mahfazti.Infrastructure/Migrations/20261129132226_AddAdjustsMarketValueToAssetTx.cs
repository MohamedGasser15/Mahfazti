using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddAdjustsMarketValueToAssetTx : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "AdjustsMarketValue",
                table: "AccountAssetTransactions",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.Sql(@"
                UPDATE t
                SET t.AdjustsMarketValue = 1
                FROM AccountAssetTransactions t
                INNER JOIN Accounts a ON a.Id = t.AccountId
                WHERE LOWER(ISNULL(a.PropertyCategory, '')) = 'business'
                  AND t.IsInitialFunding = 0
                  AND t.IsDeleted = 0
                  AND LOWER(t.Type) IN ('addcapital', 'withdrawcapital');
            ");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "AdjustsMarketValue",
                table: "AccountAssetTransactions");
        }
    }
}
