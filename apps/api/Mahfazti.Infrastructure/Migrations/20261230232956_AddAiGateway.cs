using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddAiGateway : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("IF EXISTS (SELECT 1 FROM WalletTransactions WHERE LEN(UserId) > 450) THROW 51000, 'WalletTransactions.UserId exceeds AI history index limit', 1;");
            migrationBuilder.AlterColumn<string>(
                name: "UserId",
                table: "WalletTransactions",
                type: "nvarchar(450)",
                nullable: false,
                oldClrType: typeof(string),
                oldType: "nvarchar(max)");

            migrationBuilder.CreateTable(
                name: "AiGatewayCredentials",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    Name = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    ProjectId = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    EncryptedKey = table.Column<string>(type: "nvarchar(2048)", maxLength: 2048, nullable: false),
                    IsEnabled = table.Column<bool>(type: "bit", nullable: false),
                    IsPaidVerified = table.Column<bool>(type: "bit", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AiGatewayCredentials", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "AiGatewayModels",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    ProviderModelId = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    IsEnabled = table.Column<bool>(type: "bit", nullable: false),
                    SupportsJson = table.Column<bool>(type: "bit", nullable: false),
                    InputUsdPerMillion = table.Column<decimal>(type: "decimal(18,6)", precision: 18, scale: 6, nullable: false),
                    OutputUsdPerMillion = table.Column<decimal>(type: "decimal(18,6)", precision: 18, scale: 6, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AiGatewayModels", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "AiGatewayQuotaCounters",
                columns: table => new
                {
                    Key = table.Column<string>(type: "nvarchar(220)", maxLength: 220, nullable: false),
                    Used = table.Column<long>(type: "bigint", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AiGatewayQuotaCounters", x => x.Key);
                });

            migrationBuilder.CreateTable(
                name: "AiGatewayUsages",
                columns: table => new
                {
                    Id = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: false),
                    Feature = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    PlanId = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    Source = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    Status = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    ProposedCategoryId = table.Column<int>(type: "int", nullable: true),
                    SuggestedAccountId = table.Column<int>(type: "int", nullable: true),
                    ConfirmedTransactionId = table.Column<int>(type: "int", nullable: true),
                    ConfirmedCategoryId = table.Column<int>(type: "int", nullable: true),
                    WasCorrected = table.Column<bool>(type: "bit", nullable: true),
                    ConfirmedAt = table.Column<DateTime>(type: "datetime2", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AiGatewayUsages", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "AiGatewayRoutes",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    Feature = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    PlanId = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    Role = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    Priority = table.Column<int>(type: "int", nullable: false),
                    CredentialId = table.Column<int>(type: "int", nullable: false),
                    ModelId = table.Column<int>(type: "int", nullable: false),
                    IsEnabled = table.Column<bool>(type: "bit", nullable: false),
                    UserDailyLimit = table.Column<int>(type: "int", nullable: false),
                    UserMonthlyLimit = table.Column<int>(type: "int", nullable: false),
                    GlobalDailyLimit = table.Column<int>(type: "int", nullable: false),
                    GlobalDailyBudgetUsd = table.Column<decimal>(type: "decimal(18,4)", precision: 18, scale: 4, nullable: false),
                    Rpm = table.Column<int>(type: "int", nullable: false),
                    Rpd = table.Column<int>(type: "int", nullable: false),
                    Tpm = table.Column<int>(type: "int", nullable: false),
                    MaxOutputTokens = table.Column<int>(type: "int", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AiGatewayRoutes", x => x.Id);
                    table.ForeignKey(
                        name: "FK_AiGatewayRoutes_AiGatewayCredentials_CredentialId",
                        column: x => x.CredentialId,
                        principalTable: "AiGatewayCredentials",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_AiGatewayRoutes_AiGatewayModels_ModelId",
                        column: x => x.ModelId,
                        principalTable: "AiGatewayModels",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "AiGatewayAttempts",
                columns: table => new
                {
                    Id = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UsageId = table.Column<long>(type: "bigint", nullable: false),
                    RouteId = table.Column<int>(type: "int", nullable: false),
                    ModelId = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    ProjectId = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                    Status = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    FallbackReason = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                    InputTokens = table.Column<int>(type: "int", nullable: false),
                    OutputTokens = table.Column<int>(type: "int", nullable: false),
                    LatencyMs = table.Column<int>(type: "int", nullable: false),
                    EstimatedCostUsd = table.Column<decimal>(type: "decimal(20,8)", precision: 20, scale: 8, nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AiGatewayAttempts", x => x.Id);
                    table.ForeignKey(
                        name: "FK_AiGatewayAttempts_AiGatewayUsages_UsageId",
                        column: x => x.UsageId,
                        principalTable: "AiGatewayUsages",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_WalletTransactions_VoiceHistory",
                table: "WalletTransactions",
                columns: new[] { "UserId", "Type", "CreatedAt" });

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayAttempts_CreatedAt_ModelId",
                table: "AiGatewayAttempts",
                columns: new[] { "CreatedAt", "ModelId" });

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayAttempts_UsageId",
                table: "AiGatewayAttempts",
                column: "UsageId");

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayRoutes_CredentialId",
                table: "AiGatewayRoutes",
                column: "CredentialId");

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayRoutes_Feature_PlanId_IsEnabled_Priority",
                table: "AiGatewayRoutes",
                columns: new[] { "Feature", "PlanId", "IsEnabled", "Priority" });

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayRoutes_ModelId",
                table: "AiGatewayRoutes",
                column: "ModelId");

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayUsages_UserId_Feature_CreatedAt",
                table: "AiGatewayUsages",
                columns: new[] { "UserId", "Feature", "CreatedAt" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "AiGatewayAttempts");

            migrationBuilder.DropTable(
                name: "AiGatewayQuotaCounters");

            migrationBuilder.DropTable(
                name: "AiGatewayRoutes");

            migrationBuilder.DropTable(
                name: "AiGatewayUsages");

            migrationBuilder.DropTable(
                name: "AiGatewayCredentials");

            migrationBuilder.DropTable(
                name: "AiGatewayModels");

            migrationBuilder.DropIndex(
                name: "IX_WalletTransactions_VoiceHistory",
                table: "WalletTransactions");

            migrationBuilder.AlterColumn<string>(
                name: "UserId",
                table: "WalletTransactions",
                type: "nvarchar(max)",
                nullable: false,
                oldClrType: typeof(string),
                oldType: "nvarchar(450)");
        }
    }
}
