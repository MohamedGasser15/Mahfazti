using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddWealthSnapshots : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "WealthSnapshots",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(450)", nullable: false),
                    SnapshotDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    BaseCurrency = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    NetWorth = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    TotalLiquidBalance = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    TotalAssetsValue = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    TotalDebtsAndCredit = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    ConversionStatus = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    UnconvertedCurrenciesJson = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_WealthSnapshots", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_WealthSnapshots_UserId_SnapshotDate",
                table: "WealthSnapshots",
                columns: new[] { "UserId", "SnapshotDate" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "WealthSnapshots");
        }
    }
}
