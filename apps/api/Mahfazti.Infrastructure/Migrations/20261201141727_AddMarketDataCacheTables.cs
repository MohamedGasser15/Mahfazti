using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddMarketDataCacheTables : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "MarketHistoryPointCaches",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    SeriesKey = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                    Provider = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    Market = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    Symbol = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    Currency = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: false),
                    PointDateUtc = table.Column<DateTime>(type: "datetime2", nullable: false),
                    TimestampUtc = table.Column<DateTime>(type: "datetime2", nullable: false),
                    Price = table.Column<decimal>(type: "decimal(18,8)", nullable: false),
                    Source = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: false),
                    FetchedAtUtc = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_MarketHistoryPointCaches", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "MarketProviderQuotaStates",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    Provider = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    WindowDateUtc = table.Column<DateTime>(type: "datetime2", nullable: false),
                    DayUsed = table.Column<int>(type: "int", nullable: false),
                    MonthBucket = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    MonthUsed = table.Column<int>(type: "int", nullable: false),
                    MinuteWindowStartUtc = table.Column<DateTime>(type: "datetime2", nullable: false),
                    MinuteUsed = table.Column<int>(type: "int", nullable: false),
                    RetryAfterUntilUtc = table.Column<DateTime>(type: "datetime2", nullable: true),
                    UpdatedAtUtc = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_MarketProviderQuotaStates", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "MarketQuoteCaches",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    CacheKey = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                    Provider = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    Market = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    Symbol = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    ExternalId = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: true),
                    Currency = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: false),
                    Price = table.Column<decimal>(type: "decimal(18,8)", nullable: false),
                    PriceStatus = table.Column<string>(type: "nvarchar(32)", maxLength: 32, nullable: false),
                    PriceSource = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: false),
                    PriceUpdatedAtUtc = table.Column<DateTime>(type: "datetime2", nullable: false),
                    FetchedAtUtc = table.Column<DateTime>(type: "datetime2", nullable: false),
                    HistoricalSupported = table.Column<bool>(type: "bit", nullable: false),
                    Note = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_MarketQuoteCaches", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "MarketSearchCaches",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    CacheKey = table.Column<string>(type: "nvarchar(240)", maxLength: 240, nullable: false),
                    Provider = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    PayloadJson = table.Column<string>(type: "nvarchar(max)", nullable: false),
                    FetchedAtUtc = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_MarketSearchCaches", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_MarketHistoryPointCaches_SeriesKey_PointDateUtc",
                table: "MarketHistoryPointCaches",
                columns: new[] { "SeriesKey", "PointDateUtc" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_MarketProviderQuotaStates_Provider",
                table: "MarketProviderQuotaStates",
                column: "Provider",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_MarketQuoteCaches_CacheKey",
                table: "MarketQuoteCaches",
                column: "CacheKey",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_MarketSearchCaches_CacheKey",
                table: "MarketSearchCaches",
                column: "CacheKey",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "MarketHistoryPointCaches");

            migrationBuilder.DropTable(
                name: "MarketProviderQuotaStates");

            migrationBuilder.DropTable(
                name: "MarketQuoteCaches");

            migrationBuilder.DropTable(
                name: "MarketSearchCaches");
        }
    }
}
