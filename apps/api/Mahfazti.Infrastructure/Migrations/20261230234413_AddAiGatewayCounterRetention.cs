using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddAiGatewayCounterRetention : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "LastReservedAt",
                table: "AiGatewayQuotaCounters",
                type: "datetime2",
                nullable: false,
                defaultValue: new DateTime(1, 1, 1, 0, 0, 0, 0, DateTimeKind.Unspecified));

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayQuotaCounters_LastReservedAt",
                table: "AiGatewayQuotaCounters",
                column: "LastReservedAt");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_AiGatewayQuotaCounters_LastReservedAt",
                table: "AiGatewayQuotaCounters");

            migrationBuilder.DropColumn(
                name: "LastReservedAt",
                table: "AiGatewayQuotaCounters");
        }
    }
}
