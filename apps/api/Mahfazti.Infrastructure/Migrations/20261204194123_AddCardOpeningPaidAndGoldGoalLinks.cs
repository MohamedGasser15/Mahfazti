using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddCardOpeningPaidAndGoldGoalLinks : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "IsMarkedPaid",
                table: "CreditCardStatements",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<bool>(
                name: "IsMarkedPaid",
                table: "CreditCardInstallmentPlans",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.CreateTable(
                name: "GoldGoalLinks",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(450)", nullable: false),
                    GoldAccountId = table.Column<int>(type: "int", nullable: false),
                    SavingsGoalId = table.Column<int>(type: "int", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_GoldGoalLinks", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_GoldGoalLinks_UserId_GoldAccountId_SavingsGoalId",
                table: "GoldGoalLinks",
                columns: new[] { "UserId", "GoldAccountId", "SavingsGoalId" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "GoldGoalLinks");

            migrationBuilder.DropColumn(
                name: "IsMarkedPaid",
                table: "CreditCardStatements");

            migrationBuilder.DropColumn(
                name: "IsMarkedPaid",
                table: "CreditCardInstallmentPlans");
        }
    }
}
