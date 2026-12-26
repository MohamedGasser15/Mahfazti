using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Mahfazti.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddCloudflareAdminSettings : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "CloudflareAccountId",
                table: "AiGatewaySettings",
                type: "nvarchar(100)",
                maxLength: 100,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CloudflareChatModel",
                table: "AiGatewaySettings",
                type: "nvarchar(150)",
                maxLength: 150,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "CloudflareEnabled",
                table: "AiGatewaySettings",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "CloudflareEncryptedApiToken",
                table: "AiGatewaySettings",
                type: "nvarchar(max)",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "CloudflareMaxTokens",
                table: "AiGatewaySettings",
                type: "int",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "CloudflareAccountId",
                table: "AiGatewaySettings");

            migrationBuilder.DropColumn(
                name: "CloudflareChatModel",
                table: "AiGatewaySettings");

            migrationBuilder.DropColumn(
                name: "CloudflareEnabled",
                table: "AiGatewaySettings");

            migrationBuilder.DropColumn(
                name: "CloudflareEncryptedApiToken",
                table: "AiGatewaySettings");

            migrationBuilder.DropColumn(
                name: "CloudflareMaxTokens",
                table: "AiGatewaySettings");
        }
    }
}
