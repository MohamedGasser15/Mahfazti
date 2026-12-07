using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    public partial class AddDefaultBudgetSeedVersions : Migration
    {
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "DefaultBudgetCategoriesVersion",
                table: "UserPreferences",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<int>(
                name: "DefaultBudgetGroupsVersion",
                table: "UserPreferences",
                type: "int",
                nullable: false,
                defaultValue: 0);
        }

        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "DefaultBudgetCategoriesVersion",
                table: "UserPreferences");

            migrationBuilder.DropColumn(
                name: "DefaultBudgetGroupsVersion",
                table: "UserPreferences");
        }
    }
}
