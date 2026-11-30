using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddAccountEWalletProvider : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "EWalletProvider",
                table: "Accounts",
                type: "nvarchar(60)",
                maxLength: 60,
                nullable: true);

            migrationBuilder.Sql(
                """
                UPDATE [Accounts]
                SET [EWalletProvider] = [InstitutionId],
                    [InstitutionId] = NULL
                WHERE LOWER([Type]) = 'ewallet'
                  AND [InstitutionId] IS NOT NULL;
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "EWalletProvider",
                table: "Accounts");
        }
    }
}
