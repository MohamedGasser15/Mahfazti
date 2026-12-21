using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddAiGatewayIdempotency : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "RequestKey",
                table: "AiGatewayUsages",
                type: "nvarchar(64)",
                maxLength: 64,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_AiGatewayUsages_UserId_Feature_RequestKey",
                table: "AiGatewayUsages",
                columns: new[] { "UserId", "Feature", "RequestKey" },
                unique: true,
                filter: "[RequestKey] IS NOT NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_AiGatewayUsages_UserId_Feature_RequestKey",
                table: "AiGatewayUsages");

            migrationBuilder.DropColumn(
                name: "RequestKey",
                table: "AiGatewayUsages");
        }
    }
}
