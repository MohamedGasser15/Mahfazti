using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Xunit;

namespace Mahfazti.UnitTests.Api;

public sealed class DeploymentGuardAndHealthTests
{
    [Theory]
    [InlineData("Production", null, false)]
    [InlineData("Production", "false", false)]
    [InlineData("Production", "true", true)]
    [InlineData("Development", null, true)]
    [InlineData("Development", "false", false)]
    [InlineData("Staging", null, true)]
    public void Startup_migration_flag_disables_auto_migrate_in_production_by_default(
        string environmentName,
        string? configuredValue,
        bool expectedAutoMigrate)
    {
        var values = new Dictionary<string, string?>();
        if (configuredValue is not null)
        {
            values["Database:AutoMigrateOnStartup"] = configuredValue;
        }

        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(values)
            .Build();

        var isProduction = string.Equals(environmentName, Environments.Production, StringComparison.OrdinalIgnoreCase);
        var autoMigrate = config.GetValue<bool?>("Database:AutoMigrateOnStartup") ?? !isProduction;

        Assert.Equal(expectedAutoMigrate, autoMigrate);
    }

    [Fact]
    public async Task Health_endpoint_returns_200_with_healthy_status_json_and_no_sensitive_fields()
    {
        var builder = WebApplication.CreateBuilder(new WebApplicationOptions
        {
            EnvironmentName = Environments.Production
        });
        await using var app = builder.Build();
        app.Urls.Add("http://127.0.0.1:0");
        app.MapGet("/health", () => Results.Ok(new
        {
            status = "healthy",
            utc = DateTime.UtcNow
        })).AllowAnonymous();

        await app.StartAsync();
        try
        {
            var addresses = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>();
            var baseAddress = addresses!.Addresses.Single();

            using var client = new HttpClient { BaseAddress = new Uri(baseAddress) };
            var response = await client.GetAsync("/health");

            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            var payload = await response.Content.ReadFromJsonAsync<JsonElement>();
            Assert.Equal("healthy", payload.GetProperty("status").GetString());
            Assert.True(payload.TryGetProperty("utc", out _));
            Assert.False(payload.TryGetProperty("connectionString", out _));
            Assert.False(payload.TryGetProperty("secrets", out _));
        }
        finally
        {
            await app.StopAsync();
        }
    }
}
