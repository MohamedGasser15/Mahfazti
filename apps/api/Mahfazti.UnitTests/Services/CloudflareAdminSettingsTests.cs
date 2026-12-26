using System.Text.Json;
using Mahfazti.Api.Controllers;
using Mahfazti.Core.Entities;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

namespace Mahfazti.UnitTests.Services;

public sealed class CloudflareAdminSettingsTests
{
    private static readonly string TestMasterKey = Convert.ToBase64String(Enumerable.Range(1, 32).Select(i => (byte)i).ToArray());

    private static IConfiguration BuildConfig(Dictionary<string, string?>? extra = null)
    {
        var values = new Dictionary<string, string?>
        {
            ["AiGateway:MasterKey"] = TestMasterKey,
            ["CloudflareAi:Enabled"] = "true",
            ["CloudflareAi:AccountId"] = "env-account",
            ["CloudflareAi:ApiToken"] = "env-secret-token",
            ["CloudflareAi:ChatModel"] = "@cf/meta/llama-3.1-8b-instruct"
        };
        if (extra != null)
        {
            foreach (var kv in extra)
                values[kv.Key] = kv.Value;
        }
        return new ConfigurationBuilder().AddInMemoryCollection(values).Build();
    }

    private static async Task<(SqliteConnection Conn, ApplicationDbContext Db)> CreateDbAsync()
    {
        var conn = new SqliteConnection("DataSource=:memory:");
        await conn.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(conn).Options;
        var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();
        return (conn, db);
    }

    [Fact]
    public async Task ConfigProvider_FallsBackToEnvWhenDbEmpty_AndPrefersDbWhenConfigured()
    {
        var (conn, db) = await CreateDbAsync();
        await using var _conn = conn;
        await using var _db = db;
        var config = BuildConfig();
        var cache = new MemoryCache(new MemoryCacheOptions());
        var gateway = new AiGatewayService(db, new HttpClient(), config, NullLogger<AiGatewayService>.Instance, cache);
        var provider = new CloudflareAiConfigProvider(db, gateway, config, cache, NullLogger<CloudflareAiConfigProvider>.Instance);

        // 1. DB empty -> falls back to env vars
        var envRuntime = await provider.GetRuntimeConfigAsync();
        Assert.True(envRuntime.UsingEnvFallback);
        Assert.True(envRuntime.Enabled);
        Assert.Equal("env-account", envRuntime.AccountId);
        Assert.Equal("env-secret-token", envRuntime.ApiToken);
        Assert.Equal("@cf/meta/llama-3.1-8b-instruct", envRuntime.ChatModel);

        // 2. Save DB settings -> cache still holds old value until invalidated
        db.AiGatewaySettings.Add(new AiGatewaySetting
        {
            Id = 1,
            CloudflareEnabled = false,
            CloudflareAccountId = "db-account",
            CloudflareEncryptedApiToken = gateway.EncryptKey("db-secret-token"),
            CloudflareChatModel = "@cf/meta/llama-3.1-8b-instruct-fp8-fast",
            CloudflareMaxTokens = 64
        });
        await db.SaveChangesAsync();

        var stillCached = await provider.GetRuntimeConfigAsync();
        Assert.True(stillCached.UsingEnvFallback);

        // 3. Invalidate cache -> DB wins over env (including Enabled = false)
        provider.InvalidateCache();
        var dbRuntime = await provider.GetRuntimeConfigAsync();
        Assert.False(dbRuntime.UsingEnvFallback);
        Assert.False(dbRuntime.Enabled);
        Assert.Equal("db-account", dbRuntime.AccountId);
        Assert.Equal("db-secret-token", dbRuntime.ApiToken);
        Assert.Equal("@cf/meta/llama-3.1-8b-instruct-fp8-fast", dbRuntime.ChatModel);
        Assert.Equal(64, dbRuntime.MaxTokens);
    }

    [Fact]
    public async Task AdminController_NeverLeaksApiToken_KeepsExistingTokenWhenBlank_AndInvalidatesCache()
    {
        var (conn, db) = await CreateDbAsync();
        await using var _conn = conn;
        await using var _db = db;
        var config = BuildConfig();
        var cache = new MemoryCache(new MemoryCacheOptions());
        var gateway = new AiGatewayService(db, new HttpClient(), config, NullLogger<AiGatewayService>.Instance, cache);
        var provider = new CloudflareAiConfigProvider(db, gateway, config, cache, NullLogger<CloudflareAiConfigProvider>.Instance);
        var controller = new AiGatewayAdminController(db, gateway, provider, config);

        // Prime cache with env fallback
        var initial = await provider.GetRuntimeConfigAsync();
        Assert.True(initial.UsingEnvFallback);

        // Update Cloudflare settings via PUT with token
        var putResult = await controller.UpdateCloudflare(
            new AiGatewayAdminController.CloudflareSettingsInput(
                Enabled: true,
                AccountId: "db-acc-1",
                ApiToken: "super-secret-cf-token",
                ChatModel: "@cf/meta/llama-3.1-8b-instruct-fp8-fast",
                MaxTokens: 48),
            CancellationToken.None);

        var okPut = Assert.IsType<OkObjectResult>(putResult);
        var putJson = JsonSerializer.Serialize(okPut.Value);
        Assert.DoesNotContain("super-secret-cf-token", putJson);
        Assert.DoesNotContain("Encrypted", putJson, StringComparison.OrdinalIgnoreCase);

        // Cache was invalidated immediately
        var afterPut = await provider.GetRuntimeConfigAsync();
        Assert.False(afterPut.UsingEnvFallback);
        Assert.Equal("super-secret-cf-token", afterPut.ApiToken);
        Assert.Equal(48, afterPut.MaxTokens);

        // Update again with blank ApiToken -> preserves existing encrypted token
        await controller.UpdateCloudflare(
            new AiGatewayAdminController.CloudflareSettingsInput(
                Enabled: true,
                AccountId: "db-acc-1",
                ApiToken: "   ",
                ChatModel: "",
                MaxTokens: null),
            CancellationToken.None);

        var afterBlankToken = await provider.GetRuntimeConfigAsync();
        Assert.Equal("super-secret-cf-token", afterBlankToken.ApiToken);
        Assert.Equal(AiGatewaySetting.DefaultCloudflareChatModel, afterBlankToken.ChatModel);
        Assert.Equal(AiGatewaySetting.DefaultCloudflareMaxTokens, afterBlankToken.MaxTokens);

        // Toggle endpoint disables Cloudflare and invalidates cache
        await controller.SetCloudflareEnabled(new AiGatewayAdminController.ToggleInput(false), CancellationToken.None);
        var afterToggle = await provider.GetRuntimeConfigAsync();
        Assert.False(afterToggle.Enabled);

        // GET /config never exposes the token either
        var cfgResult = await controller.Config(CancellationToken.None);
        var okCfg = Assert.IsType<OkObjectResult>(cfgResult);
        var cfgJson = JsonSerializer.Serialize(okCfg.Value);
        Assert.DoesNotContain("super-secret-cf-token", cfgJson);
        using var doc = JsonDocument.Parse(cfgJson);
        var cf = doc.RootElement.GetProperty("cloudflare");
        Assert.True(cf.GetProperty("hasApiToken").GetBoolean());
        Assert.False(cf.GetProperty("enabled").GetBoolean());
        Assert.False(cf.GetProperty("usingEnvFallback").GetBoolean());
    }
}
