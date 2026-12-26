using System.Security.Claims;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.RateLimiting;
using Mahfazti.Api.MappingConfig;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;
using Mahfazti.Core.Common;
using Mahfazti.Core.DependencyInjection;
using Mahfazti.Core.Entities;
using Mahfazti.Infrastructure.Configurations;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Data.Seeders;
using Scalar.AspNetCore;
using Mahfazti.Core.Constants;
using Mahfazti.Core.Settings;
using Mahfazti.Infrastructure.BackgroundJobs;
using Mahfazti.Api.Services;
using Mahfazti.Core.Interfaces;
using Mahfazti.Infrastructure.Services;

var builder = WebApplication.CreateBuilder(args);

// =======================
// Services
// =======================

builder.Services.AddControllers();

// Stripe Configuration
builder.Services.Configure<StripeSettings>(builder.Configuration.GetSection("Stripe"));

// DbContext
builder.Services.AddDbContext<ApplicationDbContext>(options =>
    options.UseSqlServer(
        builder.Configuration.GetConnectionString("DefaultConnection")));
builder.Services.AddHttpClient<AiGatewayService>();
builder.Services.AddScoped<IAiGateway>(provider => provider.GetRequiredService<AiGatewayService>());
builder.Services.AddScoped<ICloudflareAiConfigProvider, CloudflareAiConfigProvider>();

// Identity
builder.Services.AddIdentity<ApplicationUser, ApplicationRole>(options =>
{
    options.Password.RequireDigit = true;
    options.Password.RequiredLength = 8;
    options.Password.RequireNonAlphanumeric = false;
    options.Password.RequireUppercase = true;
    options.Password.RequireLowercase = false;
})
.AddEntityFrameworkStores<ApplicationDbContext>()
.AddDefaultTokenProviders();

// Rate Limiting
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.OnRejected = async (context, cancellationToken) =>
    {
        context.HttpContext.Response.ContentType = "application/json";
        var response = ApiResponse<object>.FailResponse(
            "تم تجاوز الحد المسموح به من الطلبات. يرجى المحاولة لاحقاً.",
            new List<string> { "Too many requests. Please try again later." });
        await context.HttpContext.Response.WriteAsJsonAsync(response, cancellationToken);
    };

    string GetClientIp(HttpContext httpContext) =>
        httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown";

    options.AddPolicy("auth-login", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            GetClientIp(httpContext),
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 10,
                Window = TimeSpan.FromMinutes(15),
                QueueLimit = 0
            }));

    options.AddPolicy("auth-send-code", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            GetClientIp(httpContext),
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 5,
                Window = TimeSpan.FromMinutes(15),
                QueueLimit = 0
            }));

    options.AddPolicy("auth-strict", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            GetClientIp(httpContext),
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 5,
                Window = TimeSpan.FromMinutes(15),
                QueueLimit = 0
            }));

    options.AddPolicy("auth-check-email", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            GetClientIp(httpContext),
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 15,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0
            }));

    options.AddPolicy("auth-admin", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            GetClientIp(httpContext),
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 5,
                Window = TimeSpan.FromMinutes(15),
                QueueLimit = 0
            }));
});

// AutoMapper
builder.Services.AddAutoMapper(cfg => { }, typeof(MappingConfig).Assembly);

// =======================
// JWT Authentication
// =======================

builder.Services.AddAuthentication(options =>
{
    options.DefaultAuthenticateScheme = "JwtBearer";
    options.DefaultChallengeScheme = "JwtBearer";
})
.AddJwtBearer("JwtBearer", options =>
{
    options.TokenValidationParameters = new TokenValidationParameters
    {
        ValidateIssuer = true,
        ValidateAudience = true,
        ValidateLifetime = true,
        ValidIssuer = builder.Configuration["Jwt:Issuer"],
        ValidAudience = builder.Configuration["Jwt:Audience"],
        IssuerSigningKey = new SymmetricSecurityKey(
            System.Text.Encoding.UTF8.GetBytes(builder.Configuration["Jwt:Key"]!)
        ),
        NameClaimType = ClaimTypes.Name,
        RoleClaimType = ClaimTypes.Role
    };
    options.Events = new Microsoft.AspNetCore.Authentication.JwtBearer.JwtBearerEvents
    {
        OnTokenValidated = async context =>
        {
            var claim = context.Principal?.FindFirstValue(ClaimTypes.NameIdentifier);
            if (!int.TryParse(claim, out var userId))
            {
                context.Fail("User not found");
                return;
            }

            var db = context.HttpContext.RequestServices.GetRequiredService<ApplicationDbContext>();
            if (!await db.Users.AnyAsync(u => u.Id == userId && !u.IsDeleted && !u.IsBanned))
                context.Fail("User no longer active");
        }
    };
})
.AddFacebook(facebookOptions =>
{
    facebookOptions.AppId = builder.Configuration["Authentication:Facebook:AppId"] ?? "";
    facebookOptions.AppSecret = builder.Configuration["Authentication:Facebook:AppSecret"] ?? "";
    facebookOptions.Scope.Add("email");
})
.AddGoogle(googleOptions =>
{
    googleOptions.ClientId = builder.Configuration["Authentication:Google:ClientId"] ?? "";
    googleOptions.ClientSecret = builder.Configuration["Authentication:Google:ClientSecret"] ?? "";
});

// MemoryCache
builder.Services.AddMemoryCache();
builder.Services.AddHttpContextAccessor();

// HttpClient for external login
builder.Services.AddHttpClient();

builder.Services.AddAuthorization(options =>
{
    options.AddPolicy("AdminPolicy", policy => policy.RequireRole(Roles.SuperAdmin, Roles.Admin));
    options.AddPolicy("UserPolicy", policy => policy.RequireRole(Roles.User));
    foreach (var perm in new[]
    {
        Permissions.AiGatewayCredentialsManage,
        Permissions.AiGatewayModelsManage,
        Permissions.AiGatewayRoutesManage,
        Permissions.AiGatewayAnalyticsView
    })
    {
        options.AddPolicy(perm, policy => policy.RequireAssertion(ctx =>
            ctx.User.IsInRole(Roles.SuperAdmin) ||
            (ctx.User.IsInRole(Roles.Admin) && ctx.User.HasClaim(Permissions.ClaimType, perm))));
    }
    options.AddPolicy("AiGatewayConfigView", policy => policy.RequireAssertion(ctx =>
        ctx.User.IsInRole(Roles.SuperAdmin) ||
        (ctx.User.IsInRole(Roles.Admin) && (
            ctx.User.HasClaim(Permissions.ClaimType, Permissions.AiGatewayCredentialsManage) ||
            ctx.User.HasClaim(Permissions.ClaimType, Permissions.AiGatewayModelsManage) ||
            ctx.User.HasClaim(Permissions.ClaimType, Permissions.AiGatewayRoutesManage) ||
            ctx.User.HasClaim(Permissions.ClaimType, Permissions.AiGatewayAnalyticsView)))));
});

// =======================
// Application & Infrastructure DI
// =======================

builder.Services.AddApplicationServices();
builder.Services.AddInfrastructureRepositories();
builder.Services.AddScoped<IFirebaseNotificationService, FirebaseNotificationService>();
builder.Services.AddScoped<AccountClosureService>();
builder.Services.AddHostedService<ExchangeRateSyncBackgroundService>();
builder.Services.AddHostedService<MetalValuationSnapshotBackgroundService>();
builder.Services.AddHostedService<Mahfazti.Infrastructure.BackgroundJobs.CertificatePayoutBackgroundService>();
builder.Services.AddHostedService<Mahfazti.Infrastructure.BackgroundJobs.RecurringIncomeBackgroundService>();
builder.Services.AddHostedService<AssetValuationReminderBackgroundService>();

// =======================
// OpenAPI + Scalar
// =======================

builder.Services.AddOpenApi(options =>
{
    options.AddDocumentTransformer((document, context, cancellationToken) =>
    {
        document.Info = new OpenApiInfo
        {
            Title = "Mahfazti API",
            Version = "v1",
            Description = "Simple Wallet Management API"
        };

        document.Components ??= new OpenApiComponents();
        document.Components.SecuritySchemes = new Dictionary<string, IOpenApiSecurityScheme>
        {
            ["Bearer"] = new OpenApiSecurityScheme
            {
                Type = SecuritySchemeType.Http,
                Scheme = "bearer",
                BearerFormat = "JWT",
                In = ParameterLocation.Header,
                Description = "Bearer {your JWT token}"
            }
        };

        foreach (var path in document.Paths.Values)
        {
            if (path.Operations is null) continue;
            foreach (var operation in path.Operations)
            {
                operation.Value.Security = new List<OpenApiSecurityRequirement>
                {
                    new OpenApiSecurityRequirement
                    {
                        [new OpenApiSecuritySchemeReference("Bearer", document)] = new List<string> { "Admin", "User" }
                    }
                };
            }
        }

        return Task.CompletedTask;
    });
});

// CORS
builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowAll", policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyHeader()
              .AllowAnyMethod();
    });
});

var app = builder.Build();

// =======================
// Middleware
// =======================

app.UseHttpsRedirection();
app.UseStaticFiles();
app.UseCors("AllowAll");
app.UseRateLimiter();

app.UseAuthentication();
app.UseAuthorization();

// =======================
// Endpoints
// =======================

app.MapControllers();

// Scalar + OpenAPI
app.MapOpenApi();

app.MapScalarApiReference(options =>
{
    options.Title = "Mahfazti API Docs";
    options.Theme = ScalarTheme.BluePlanet;
});

app.MapGet("/health", () => Results.Ok(new
{
    status = "healthy",
    utc = DateTime.UtcNow
})).AllowAnonymous();

app.MapGet("/", context =>
{
    context.Response.Redirect("/scalar");
    return Task.CompletedTask;
});
var autoMigrateOnStartup = builder.Configuration.GetValue<bool?>("Database:AutoMigrateOnStartup")
    ?? !app.Environment.IsProduction();
var autoSeedOnStartup = builder.Configuration.GetValue<bool?>("Database:AutoSeedOnStartup")
    ?? !app.Environment.IsProduction();

if (autoMigrateOnStartup || autoSeedOnStartup)
{
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
    if (autoMigrateOnStartup)
    {
        await db.Database.MigrateAsync();
    }

    if (autoSeedOnStartup)
    {
        await CategorySeeder.SeedAsync(db);
        await CurrencySeeder.SeedAsync(db);
        await FinancialInstitutionSeeder.SeedAsync(db);
        await SubscriptionSeeder.SeedAsync(db);

        var roleManager = scope.ServiceProvider.GetRequiredService<RoleManager<ApplicationRole>>();
        await RoleSeeder.SeedAsync(roleManager);
    }
}
app.Run();
