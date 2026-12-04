using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddIndependentSavingsGoals : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_CertificateGoalLinks_UserId_CertificateAccountId_GoalAccountId",
                table: "CertificateGoalLinks");

            migrationBuilder.AlterColumn<int>(
                name: "GoalAccountId",
                table: "CertificateGoalLinks",
                type: "int",
                nullable: true,
                oldClrType: typeof(int),
                oldType: "int");

            migrationBuilder.AddColumn<int>(
                name: "SavingsGoalId",
                table: "CertificateGoalLinks",
                type: "int",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "SavingsGoals",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(max)", nullable: false),
                    Name = table.Column<string>(type: "nvarchar(150)", maxLength: 150, nullable: false),
                    Currency = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    TargetAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    ContributedAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    LegacySavingsAccountId = table.Column<int>(type: "int", nullable: true),
                    TargetDate = table.Column<DateTime>(type: "datetime2", nullable: true),
                    IsDeleted = table.Column<bool>(type: "bit", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_SavingsGoals", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_CertificateGoalLinks_UserId_CertificateAccountId_GoalAccountId",
                table: "CertificateGoalLinks",
                columns: new[] { "UserId", "CertificateAccountId", "GoalAccountId" },
                unique: true,
                filter: "[GoalAccountId] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_CertificateGoalLinks_UserId_CertificateAccountId_SavingsGoalId",
                table: "CertificateGoalLinks",
                columns: new[] { "UserId", "CertificateAccountId", "SavingsGoalId" },
                unique: true,
                filter: "[SavingsGoalId] IS NOT NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "SavingsGoals");

            migrationBuilder.DropIndex(
                name: "IX_CertificateGoalLinks_UserId_CertificateAccountId_GoalAccountId",
                table: "CertificateGoalLinks");

            migrationBuilder.DropIndex(
                name: "IX_CertificateGoalLinks_UserId_CertificateAccountId_SavingsGoalId",
                table: "CertificateGoalLinks");

            migrationBuilder.DropColumn(
                name: "SavingsGoalId",
                table: "CertificateGoalLinks");

            migrationBuilder.AlterColumn<int>(
                name: "GoalAccountId",
                table: "CertificateGoalLinks",
                type: "int",
                nullable: false,
                defaultValue: 0,
                oldClrType: typeof(int),
                oldType: "int",
                oldNullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_CertificateGoalLinks_UserId_CertificateAccountId_GoalAccountId",
                table: "CertificateGoalLinks",
                columns: new[] { "UserId", "CertificateAccountId", "GoalAccountId" },
                unique: true);
        }
    }
}
