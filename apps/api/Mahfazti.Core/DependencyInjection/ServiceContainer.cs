using Microsoft.Extensions.DependencyInjection;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;

namespace Mahfazti.Core.DependencyInjection
{
    /// <summary>
    /// Handles dependency injection for Application layer services.
    /// </summary>
    public static class ServiceContainer
    {
        /// <summary>
        /// Registers all Application-level services into the DI container.
        /// </summary>
        /// <param name="services">The service collection used for dependency injection.</param>
        /// <returns>The updated service collection.</returns>
        public static IServiceCollection AddApplicationServices(this IServiceCollection services)
        {
            services.AddMemoryCache();
            services.AddScoped<IEmailSender, EmailSender>();
            services.AddScoped<IEmailTemplateService, EmailTemplateService>();
            services.AddScoped<IUserService, UserService>();
            services.AddScoped<IAuthService, AuthService>();
            services.AddScoped<IAccountService, AccountService>();
            services.AddScoped<IWalletService, WalletService>();
            services.AddScoped<ICreditCardInstallmentReconciler, CreditCardInstallmentReconciler>();
            services.AddScoped<ICreditCardService, CreditCardService>();
            services.AddScoped<ICertificateService, CertificateService>();
            services.AddScoped<ISavingsGoalService, SavingsGoalService>();
            services.AddSingleton<IMarketDataService, MarketDataService>();
            services.AddScoped<IPortfolioService, PortfolioService>();
            services.AddScoped<IBudgetService, BudgetService>();
            services.AddScoped<ICategoryService, CategoryService>();
            services.AddScoped<ICategoryGroupService, CategoryGroupService>();
            services.AddScoped<IRecurringBillService, RecurringBillService>();
            services.AddScoped<IRecurringIncomeService, RecurringIncomeService>();
            services.AddScoped<IVoiceExpenseService, VoiceExpenseService>();
            services.AddScoped<VoiceHistoryMatcher>();
            services.AddHttpClient<ISemanticCategoryMatcher, CloudflareChatCategoryMatcher>(client =>
            {
                client.Timeout = TimeSpan.FromSeconds(4);
            });
            services.AddHttpClient<IAiFinancialService, AiFinancialService>();
            services.AddScoped<IProfileService, ProfileService>();
            services.AddScoped<ITokenService, TokenService>();
            services.AddScoped<IExternalLoginService, ExternalLoginService>();
            services.AddScoped<IAdminUserService, AdminUserService>();
            services.AddScoped<IAuditLogService, AuditLogService>();
            services.AddScoped<IRoleService, RoleService>();
            services.AddHttpClient<IExchangeRateService, ExchangeRateService>();
            services.AddHttpClient<IPreciousMetalsService, PreciousMetalsService>();
            services.AddHttpClient<IMetalHistoricalDataService, MetalHistoricalDataService>();
            services.AddScoped<ICurrencyService, CurrencyService>();
            services.AddScoped<IFinancialInstitutionService, FinancialInstitutionService>();
            services.AddScoped<ISubscriptionService, SubscriptionService>();
            services.AddScoped<IStripePaymentService, StripePaymentService>();
            return services;
        }
    }
}
