using System.ComponentModel.DataAnnotations;
using Mahfazti.Core.Constants;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;

namespace Mahfazti.Api.Controllers;

[ApiController]
[Route("api/admin/ai-gateway")]
[Authorize(Policy = "AdminPolicy")]
public sealed class AiGatewayAdminController : ControllerBase
{
    private readonly ApplicationDbContext _db;
    private readonly AiGatewayService _gateway;
    private readonly ICloudflareAiConfigProvider _cloudflareConfig;
    private readonly IConfiguration _config;

    public AiGatewayAdminController(
        ApplicationDbContext db,
        AiGatewayService gateway,
        ICloudflareAiConfigProvider cloudflareConfig,
        IConfiguration config)
    {
        _db = db;
        _gateway = gateway;
        _cloudflareConfig = cloudflareConfig;
        _config = config;
    }

    private object BuildSafeCloudflareDto(AiGatewaySetting? setting)
    {
        var dbHasCreds = !string.IsNullOrWhiteSpace(setting?.CloudflareAccountId) &&
                         !string.IsNullOrWhiteSpace(setting?.CloudflareEncryptedApiToken);
        var envEnabled = _config.GetValue<bool>("CloudflareAi:Enabled");
        var envAccountId = _config["CloudflareAi:AccountId"]?.Trim() ?? string.Empty;
        var envHasCreds = !string.IsNullOrWhiteSpace(envAccountId) &&
                          !string.IsNullOrWhiteSpace(_config["CloudflareAi:ApiToken"]);
        var envModel = _config["CloudflareAi:ChatModel"]?.Trim();
        var envMaxTokens = _config.GetValue<int?>("CloudflareAi:MaxTokens");

        return new
        {
            enabled = dbHasCreds ? setting!.CloudflareEnabled : (envEnabled && envHasCreds),
            accountId = dbHasCreds ? setting!.CloudflareAccountId!.Trim() : envAccountId,
            hasApiToken = dbHasCreds || envHasCreds,
            chatModel = !string.IsNullOrWhiteSpace(setting?.CloudflareChatModel)
                ? setting!.CloudflareChatModel!.Trim()
                : (!string.IsNullOrWhiteSpace(envModel) ? envModel : AiGatewaySetting.DefaultCloudflareChatModel),
            maxTokens = setting?.CloudflareMaxTokens is >= 16 and <= 256
                ? setting!.CloudflareMaxTokens.Value
                : (envMaxTokens is >= 16 and <= 256 ? envMaxTokens.Value : AiGatewaySetting.DefaultCloudflareMaxTokens),
            usingEnvFallback = !dbHasCreds
        };
    }

    [HttpGet("config")]
    [Authorize(Policy = "AiGatewayConfigView")]
    public async Task<IActionResult> Config(CancellationToken token)
    {
        var setting = await _db.AiGatewaySettings.AsNoTracking()
            .FirstOrDefaultAsync(s => s.Id == 1, token);

        return Ok(new
        {
            cloudEnabled = setting?.CloudEnabled ?? false,
            cloudflare = BuildSafeCloudflareDto(setting),
            credentials = await _db.AiGatewayCredentials.AsNoTracking().Select(c => new
            { c.Id, c.Name, c.ProjectId, c.IsEnabled, c.IsPaidVerified, c.CreatedAt }).ToListAsync(token),
            models = await _db.AiGatewayModels.AsNoTracking().ToListAsync(token),
            routes = await _db.AiGatewayRoutes.AsNoTracking().ToListAsync(token)
        });
    }

    public sealed record CloudflareSettingsInput(
        bool Enabled,
        string? AccountId,
        string? ApiToken,
        string? ChatModel,
        int? MaxTokens);

    [HttpPut("cloudflare")]
    [Authorize(Policy = Permissions.AiGatewayCredentialsManage)]
    public async Task<IActionResult> UpdateCloudflare([FromBody] CloudflareSettingsInput input, CancellationToken token)
    {
        var accountId = input.AccountId?.Trim();
        var chatModel = input.ChatModel?.Trim();
        if (accountId?.Length > 100 || chatModel?.Length > 150 ||
            (input.MaxTokens.HasValue && input.MaxTokens.Value is < 16 or > 256))
            return BadRequest("Invalid Cloudflare AI configuration.");

        var setting = await _db.AiGatewaySettings.FindAsync([1], token);
        if (setting == null)
        {
            setting = new AiGatewaySetting { Id = 1 };
            _db.AiGatewaySettings.Add(setting);
        }

        setting.CloudflareEnabled = input.Enabled;
        setting.CloudflareAccountId = string.IsNullOrWhiteSpace(accountId) ? null : accountId;
        setting.CloudflareChatModel = string.IsNullOrWhiteSpace(chatModel)
            ? AiGatewaySetting.DefaultCloudflareChatModel
            : chatModel;
        setting.CloudflareMaxTokens = input.MaxTokens ?? AiGatewaySetting.DefaultCloudflareMaxTokens;

        if (!string.IsNullOrWhiteSpace(input.ApiToken))
            setting.CloudflareEncryptedApiToken = _gateway.EncryptKey(input.ApiToken.Trim());

        await _db.SaveChangesAsync(token);
        _cloudflareConfig.InvalidateCache();
        return Ok(BuildSafeCloudflareDto(setting));
    }

    [HttpPatch("cloudflare/enabled")]
    [Authorize(Policy = Permissions.AiGatewayCredentialsManage)]
    public async Task<IActionResult> SetCloudflareEnabled([FromBody] ToggleInput input, CancellationToken token)
    {
        var setting = await _db.AiGatewaySettings.FindAsync([1], token);
        if (setting == null)
        {
            setting = new AiGatewaySetting { Id = 1 };
            _db.AiGatewaySettings.Add(setting);
        }

        setting.CloudflareEnabled = input.Enabled;
        await _db.SaveChangesAsync(token);
        _cloudflareConfig.InvalidateCache();
        return Ok(new { enabled = setting.CloudflareEnabled });
    }

    public sealed record CredentialInput([Required] string Name, [Required] string ProjectId,
        [Required] string ApiKey, bool IsPaidVerified);

    public sealed record UpdateCredentialInput([Required] string Name, [Required] string ProjectId,
        string? ApiKey, bool IsPaidVerified);

    [HttpPost("credentials")]
    [Authorize(Policy = Permissions.AiGatewayCredentialsManage)]
    public async Task<IActionResult> AddCredential(CredentialInput input, CancellationToken token)
    {
        if (input.Name.Length > 100 || input.ProjectId.Length > 100 || input.ApiKey.Length < 16)
            return BadRequest("Invalid credential metadata");
        var entry = new AiGatewayCredential
        {
            Name = input.Name.Trim(), ProjectId = input.ProjectId.Trim(),
            EncryptedKey = _gateway.EncryptKey(input.ApiKey.Trim()),
            IsPaidVerified = input.IsPaidVerified
        };
        _db.AiGatewayCredentials.Add(entry);
        await _db.SaveChangesAsync(token);
        return Ok(new { entry.Id, entry.Name, entry.ProjectId, entry.IsEnabled, entry.IsPaidVerified });
    }

    [HttpPut("credentials/{id:int}")]
    [Authorize(Policy = Permissions.AiGatewayCredentialsManage)]
    public async Task<IActionResult> UpdateCredential(int id, UpdateCredentialInput input, CancellationToken token)
    {
        if (string.IsNullOrWhiteSpace(input.Name) || input.Name.Length > 100 ||
            string.IsNullOrWhiteSpace(input.ProjectId) || input.ProjectId.Length > 100 ||
            (!string.IsNullOrWhiteSpace(input.ApiKey) && input.ApiKey.Trim().Length < 16))
            return BadRequest("Invalid credential metadata");
        var entry = await _db.AiGatewayCredentials.FindAsync([id], token);
        if (entry == null) return NotFound();
        if (entry.ProjectId != input.ProjectId.Trim() &&
            await _db.AiGatewayRoutes.AnyAsync(r => r.CredentialId == id, token))
            return BadRequest("Disable and remove project routes before changing its project ID.");
        entry.Name = input.Name.Trim();
        entry.ProjectId = input.ProjectId.Trim();
        if (!string.IsNullOrWhiteSpace(input.ApiKey)) entry.EncryptedKey = _gateway.EncryptKey(input.ApiKey.Trim());
        entry.IsPaidVerified = input.IsPaidVerified;
        await _db.SaveChangesAsync(token);
        return Ok(new { entry.Id, entry.Name, entry.ProjectId, entry.IsEnabled, entry.IsPaidVerified });
    }

    [HttpPatch("credentials/{id:int}/enabled")]
    [Authorize(Policy = Permissions.AiGatewayCredentialsManage)]
    public async Task<IActionResult> ToggleCredential(int id, [FromBody] ToggleInput input, CancellationToken token)
    {
        var entry = await _db.AiGatewayCredentials.FindAsync([id], token);
        if (entry == null) return NotFound();
        entry.IsEnabled = input.Enabled;
        await _db.SaveChangesAsync(token);
        return Ok();
    }

    public sealed record ToggleInput(bool Enabled);

    [HttpPatch("cloud-enabled")]
    [Authorize(Policy = Permissions.AiGatewayRoutesManage)]
    public async Task<IActionResult> SetCloudEnabled([FromBody] ToggleInput input, CancellationToken token)
    {
        var setting = await _db.AiGatewaySettings.FindAsync([1], token);
        if (setting == null)
        {
            setting = new AiGatewaySetting { Id = 1 };
            _db.AiGatewaySettings.Add(setting);
        }
        setting.CloudEnabled = input.Enabled;
        await _db.SaveChangesAsync(token);
        return Ok(new { setting.CloudEnabled });
    }
    [HttpGet("credentials/{id:int}/provider-models")]
    [Authorize(Policy = Permissions.AiGatewayModelsManage)]
    public async Task<IActionResult> ListProviderModels(int id, CancellationToken token)
    {
        try
        {
            var models = await _gateway.ListProviderModelsAsync(id, token);
            return Ok(models);
        }
        catch (KeyNotFoundException)
        {
            return NotFound("Credential not found or disabled.");
        }
        catch (HttpRequestException)
        {
            return StatusCode(502, "Could not fetch models from provider.");
        }
    }

    public sealed record ModelInput([Required] string ProviderModelId, bool IsEnabled, bool SupportsJson,
        decimal InputUsdPerMillion, decimal OutputUsdPerMillion);

    [HttpPost("models")]
    [Authorize(Policy = Permissions.AiGatewayModelsManage)]
    public async Task<IActionResult> AddModel(ModelInput input, CancellationToken token)
    {
        if (!ValidModel(input)) return BadRequest("Invalid model configuration");
        var model = new AiGatewayModel
        {
            ProviderModelId = input.ProviderModelId, IsEnabled = input.IsEnabled,
            SupportsJson = input.SupportsJson, InputUsdPerMillion = input.InputUsdPerMillion,
            OutputUsdPerMillion = input.OutputUsdPerMillion
        };
        _db.AiGatewayModels.Add(model);
        await _db.SaveChangesAsync(token);
        return Ok(model);
    }

    [HttpPut("models/{id:int}")]
    [Authorize(Policy = Permissions.AiGatewayModelsManage)]
    public async Task<IActionResult> UpdateModel(int id, ModelInput input, CancellationToken token)
    {
        if (!ValidModel(input)) return BadRequest("Invalid model configuration");
        var model = await _db.AiGatewayModels.FindAsync([id], token);
        if (model == null) return NotFound();
        model.ProviderModelId = input.ProviderModelId;
        model.IsEnabled = input.IsEnabled;
        model.SupportsJson = input.SupportsJson;
        model.InputUsdPerMillion = input.InputUsdPerMillion;
        model.OutputUsdPerMillion = input.OutputUsdPerMillion;
        await _db.SaveChangesAsync(token);
        return Ok(model);
    }

    [HttpDelete("models/{id:int}")]
    [Authorize(Policy = Permissions.AiGatewayModelsManage)]
    public async Task<IActionResult> DeleteModel(int id, CancellationToken token)
    {
        var model = await _db.AiGatewayModels.FindAsync([id], token);
        if (model == null) return NotFound();
        if (await _db.AiGatewayRoutes.AnyAsync(r => r.ModelId == id, token))
            return BadRequest("Remove or update routes using this model before deleting it.");
        _db.AiGatewayModels.Remove(model);
        await _db.SaveChangesAsync(token);
        return NoContent();
    }

    private static bool ValidModel(ModelInput input) =>
        System.Text.RegularExpressions.Regex.IsMatch(input.ProviderModelId ?? "", @"^[a-zA-Z0-9._-]{3,100}$") &&
        input.InputUsdPerMillion >= 0 && input.OutputUsdPerMillion >= 0;

    public sealed record RouteInput(
        [Required] string Feature,
        [Required] string PlanId,
        [Required] string Role,
        int Priority,
        int CredentialId,
        int ModelId,
        bool IsEnabled,
        int UserDailyLimit,
        int UserMonthlyLimit,
        int GlobalDailyLimit,
        decimal GlobalDailyBudgetUsd,
        int Rpm,
        int Rpd,
        int Tpm,
        int MaxOutputTokens);

    [HttpPost("routes")]
    [Authorize(Policy = Permissions.AiGatewayRoutesManage)]
    public async Task<IActionResult> AddRoute(RouteInput input, CancellationToken token)
    {
        var route = MapRoute(new AiGatewayRoute(), input);
        if (!ValidRoute(route)) return BadRequest("Invalid route configuration");
        _db.AiGatewayRoutes.Add(route);
        await _db.SaveChangesAsync(token);
        return Ok(route);
    }

    [HttpPut("routes/{id:int}")]
    [Authorize(Policy = Permissions.AiGatewayRoutesManage)]
    public async Task<IActionResult> UpdateRoute(int id, RouteInput input, CancellationToken token)
    {
        var route = await _db.AiGatewayRoutes.FindAsync([id], token);
        if (route == null) return NotFound();
        var candidate = MapRoute(new AiGatewayRoute { Id = id }, input);
        if (!ValidRoute(candidate)) return BadRequest("Invalid route configuration");
        MapRoute(route, input);
        await _db.SaveChangesAsync(token);
        return Ok(route);
    }

    private static AiGatewayRoute MapRoute(AiGatewayRoute route, RouteInput input)
    {
        route.Feature = input.Feature;
        route.PlanId = input.PlanId;
        route.Role = input.Role;
        route.Priority = input.Priority;
        route.CredentialId = input.CredentialId;
        route.ModelId = input.ModelId;
        route.IsEnabled = input.IsEnabled;
        route.UserDailyLimit = input.UserDailyLimit;
        route.UserMonthlyLimit = input.UserMonthlyLimit;
        route.GlobalDailyLimit = input.GlobalDailyLimit;
        route.GlobalDailyBudgetUsd = input.GlobalDailyBudgetUsd;
        route.Rpm = input.Rpm;
        route.Rpd = input.Rpd;
        route.Tpm = input.Tpm;
        route.MaxOutputTokens = input.MaxOutputTokens;
        return route;
    }

    private bool ValidRoute(AiGatewayRoute r)
    {
        var projectId = _db.AiGatewayCredentials.Where(c => c.Id == r.CredentialId)
            .Select(c => c.ProjectId).FirstOrDefault();
        if (projectId == null) return false;
        var isFree = r.PlanId == "plan-free";
        // Paid and free user traffic must not share a Google Cloud project's quotas.
        if (_db.AiGatewayRoutes.Any(existing => existing.Id != r.Id &&
            existing.Credential.ProjectId == projectId &&
            (existing.PlanId == "plan-free") != isFree)) return false;
        return new[] { "voice", "ask", "receipt", "insights" }.Contains(r.Feature) &&
        new[] { "primary", "fallback", "emergency" }.Contains(r.Role) &&
        !string.IsNullOrWhiteSpace(r.PlanId) && r.UserDailyLimit > 0 &&
        r.UserMonthlyLimit > 0 && r.GlobalDailyLimit > 0 && r.GlobalDailyBudgetUsd > 0 &&
        r.Rpm > 0 && r.Rpd > 0 && r.Tpm > 0 && r.MaxOutputTokens is >= 64 and <= 2048 &&
        _db.AiGatewayCredentials.Any(c => c.Id == r.CredentialId) &&
        _db.AiGatewayModels.Any(m => m.Id == r.ModelId);
    }

    [HttpGet("analytics")]
    [Authorize(Policy = Permissions.AiGatewayAnalyticsView)]
    public async Task<IActionResult> Analytics([FromQuery] int days = 30, CancellationToken token = default)
    {
        var since = DateTime.UtcNow.AddDays(-Math.Clamp(days, 1, 90));
        var requests = await _db.AiGatewayUsages.AsNoTracking().Where(x => x.CreatedAt >= since)
            .GroupBy(x => new { x.Feature, x.PlanId, x.Source, x.Status })
            .Select(g => new { g.Key.Feature, g.Key.PlanId, g.Key.Source, g.Key.Status, Count = g.Count() })
            .ToListAsync(token);
        var attempts = await _db.AiGatewayAttempts.AsNoTracking().Where(x => x.CreatedAt >= since)
            .GroupBy(x => new { x.ModelId, x.ProjectId, x.CredentialId, x.Status, x.FallbackReason })
            .Select(g => new { g.Key.ModelId, g.Key.ProjectId, g.Key.CredentialId, g.Key.Status, g.Key.FallbackReason,
                Count = g.Count(), InputTokens = g.Sum(x => x.InputTokens), OutputTokens = g.Sum(x => x.OutputTokens),
                EstimatedCostUsd = g.Sum(x => x.EstimatedCostUsd), AverageLatencyMs = g.Average(x => x.LatencyMs) })
            .ToListAsync(token);
        var voice = _db.AiGatewayUsages.AsNoTracking().Where(x => x.Feature == "voice" && x.CreatedAt >= since);
        var total = await voice.CountAsync(token);
        var local = await voice.CountAsync(x => x.Source == "local", token);
        var history = await voice.CountAsync(x => x.Source == "history", token);
        var semantic = await voice.CountAsync(x => x.Source == "semantic", token);
        var cloud = await voice.CountAsync(x => x.Source == "cloud", token);
        var confirmed = await voice.CountAsync(x => x.ConfirmedAt != null, token);
        var corrected = await voice.CountAsync(x => x.WasCorrected == true, token);
        var confirmedHistory = await voice.CountAsync(x => x.Source == "history" && x.ConfirmedAt != null, token);
        var correctedHistory = await voice.CountAsync(x => x.Source == "history" && x.WasCorrected == true, token);
        var successfulAttempts = _db.AiGatewayAttempts.AsNoTracking()
            .Where(x => x.CreatedAt >= since && x.Status == "success");
        var sampleCount = await successfulAttempts.CountAsync(token);
        var averageTokens = sampleCount == 0 ? 0 : await successfulAttempts
            .AverageAsync(x => x.InputTokens + x.OutputTokens, token);
        var averageCost = sampleCount == 0 ? 0m : await successfulAttempts
            .AverageAsync(x => x.EstimatedCostUsd, token);
        var estimatedAvoided = await voice.CountAsync(x =>
            (x.Source == "local" || x.Source == "history" || x.Source == "semantic") && x.ConfirmedAt != null, token);
        var summary = new
        {
            totalVoiceRequests = total,
            localParserCompletionRate = total == 0 ? 0 : 100d * (local + history + semantic) / total,
            semanticRequests = semantic,
            cloudflareCompletionRate = total == 0 ? 0 : 100d * semantic / total,
            historyMatchingAcceptanceRate = confirmedHistory == 0 ? 0 :
                100d * (confirmedHistory - correctedHistory) / confirmedHistory,
            cloudFallbackRate = total == 0 ? 0 : 100d * cloud / total,
            userCorrectionRate = confirmed == 0 ? 0 : 100d * corrected / confirmed,
            estimatedAiRequestsAvoided = estimatedAvoided,
            estimatedTokensSaved = estimatedAvoided * averageTokens,
            estimatedCostSavedUsd = estimatedAvoided * averageCost,
            savingsBaselineAttempts = sampleCount
        };
        return Ok(new { requests, attempts, summary });
    }
}
