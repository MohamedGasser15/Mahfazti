using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddBudgetEnhancements : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "IsMonthlyBudgetSet",
                table: "UserBudgets",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "Scope",
                table: "UserBudgets",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: false,
                defaultValue: "this_month");

            migrationBuilder.CreateTable(
                name: "BudgetBillingCycleRules",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(450)", nullable: false),
                    StartDay = table.Column<int>(type: "int", nullable: false),
                    EffectiveFromDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    AbsorbPrevious = table.Column<bool>(type: "bit", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_BudgetBillingCycleRules", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "GroupBudgets",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserBudgetId = table.Column<int>(type: "int", nullable: false),
                    GroupId = table.Column<string>(type: "nvarchar(60)", maxLength: 60, nullable: false),
                    BudgetAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_GroupBudgets", x => x.Id);
                    table.ForeignKey(
                        name: "FK_GroupBudgets_UserBudgets_UserBudgetId",
                        column: x => x.UserBudgetId,
                        principalTable: "UserBudgets",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_GroupBudgets_UserCategoryGroups_GroupId",
                        column: x => x.GroupId,
                        principalTable: "UserCategoryGroups",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_BudgetBillingCycleRules_UserId_EffectiveFromDate",
                table: "BudgetBillingCycleRules",
                columns: new[] { "UserId", "EffectiveFromDate" });

            migrationBuilder.CreateIndex(
                name: "IX_GroupBudgets_GroupId",
                table: "GroupBudgets",
                column: "GroupId");

            migrationBuilder.CreateIndex(
                name: "IX_GroupBudgets_UserBudgetId_GroupId",
                table: "GroupBudgets",
                columns: new[] { "UserBudgetId", "GroupId" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "BudgetBillingCycleRules");

            migrationBuilder.DropTable(
                name: "GroupBudgets");

            migrationBuilder.DropColumn(
                name: "IsMonthlyBudgetSet",
                table: "UserBudgets");

            migrationBuilder.DropColumn(
                name: "Scope",
                table: "UserBudgets");
        }
    }
}
