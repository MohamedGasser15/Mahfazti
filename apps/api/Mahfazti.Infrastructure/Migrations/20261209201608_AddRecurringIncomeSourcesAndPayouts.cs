using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddRecurringIncomeSourcesAndPayouts : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "RecurringIncomeSources",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(max)", nullable: false),
                    Name = table.Column<string>(type: "nvarchar(150)", maxLength: 150, nullable: false),
                    IconCode = table.Column<int>(type: "int", nullable: false),
                    ExpectedAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    Currency = table.Column<string>(type: "nvarchar(10)", maxLength: 10, nullable: false),
                    CategoryId = table.Column<int>(type: "int", nullable: true),
                    DepositAccountId = table.Column<int>(type: "int", nullable: false),
                    Frequency = table.Column<string>(type: "nvarchar(30)", maxLength: 30, nullable: false),
                    CustomInterval = table.Column<int>(type: "int", nullable: true),
                    CustomUnit = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: true),
                    NextExpectedDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    AnchorDay = table.Column<int>(type: "int", nullable: false),
                    RecordingMode = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    Notes = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    IsActive = table.Column<bool>(type: "bit", nullable: false),
                    IsDeleted = table.Column<bool>(type: "bit", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    UpdatedAt = table.Column<DateTime>(type: "datetime2", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_RecurringIncomeSources", x => x.Id);
                    table.ForeignKey(
                        name: "FK_RecurringIncomeSources_Accounts_DepositAccountId",
                        column: x => x.DepositAccountId,
                        principalTable: "Accounts",
                        principalColumn: "Id");
                    table.ForeignKey(
                        name: "FK_RecurringIncomeSources_Categories_CategoryId",
                        column: x => x.CategoryId,
                        principalTable: "Categories",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                });

            migrationBuilder.CreateTable(
                name: "RecurringIncomePayouts",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    UserId = table.Column<string>(type: "nvarchar(max)", nullable: false),
                    RecurringIncomeSourceId = table.Column<int>(type: "int", nullable: false),
                    ScheduledDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    RecordedDate = table.Column<DateTime>(type: "datetime2", nullable: false),
                    SourceAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    CreditedAmount = table.Column<decimal>(type: "decimal(18,2)", nullable: false),
                    ExchangeRate = table.Column<decimal>(type: "decimal(18,6)", nullable: false),
                    WalletTransactionId = table.Column<int>(type: "int", nullable: false),
                    RecordingType = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    IsDeleted = table.Column<bool>(type: "bit", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_RecurringIncomePayouts", x => x.Id);
                    table.ForeignKey(
                        name: "FK_RecurringIncomePayouts_RecurringIncomeSources_RecurringIncomeSourceId",
                        column: x => x.RecurringIncomeSourceId,
                        principalTable: "RecurringIncomeSources",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_RecurringIncomePayouts_WalletTransactions_WalletTransactionId",
                        column: x => x.WalletTransactionId,
                        principalTable: "WalletTransactions",
                        principalColumn: "Id");
                });

            migrationBuilder.CreateIndex(
                name: "IX_RecurringIncomePayouts_RecurringIncomeSourceId_ScheduledDate",
                table: "RecurringIncomePayouts",
                columns: new[] { "RecurringIncomeSourceId", "ScheduledDate" },
                unique: true,
                filter: "[IsDeleted] = 0");

            migrationBuilder.CreateIndex(
                name: "IX_RecurringIncomePayouts_WalletTransactionId",
                table: "RecurringIncomePayouts",
                column: "WalletTransactionId");

            migrationBuilder.CreateIndex(
                name: "IX_RecurringIncomeSources_CategoryId",
                table: "RecurringIncomeSources",
                column: "CategoryId");

            migrationBuilder.CreateIndex(
                name: "IX_RecurringIncomeSources_DepositAccountId",
                table: "RecurringIncomeSources",
                column: "DepositAccountId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "RecurringIncomePayouts");

            migrationBuilder.DropTable(
                name: "RecurringIncomeSources");
        }
    }
}
