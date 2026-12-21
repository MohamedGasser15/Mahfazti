using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;
using Mahfazti.Core.Entities;

namespace Mahfazti.Infrastructure.Data
{
    public class ApplicationDbContext : IdentityDbContext<ApplicationUser, ApplicationRole, int>
    {
        public DbSet<Account> Accounts { get; set; }
        public DbSet<WalletTransaction> WalletTransactions { get; set; }
        public DbSet<CategoryBudget> CategoryBudgets { get; set; }
        public DbSet<GroupBudget> GroupBudgets { get; set; }
        public DbSet<UserBudget> UserBudgets { get; set; }
        public DbSet<BudgetBillingCycleRule> BudgetBillingCycleRules { get; set; }
        public DbSet<Category> Categories { get; set; }
        public DbSet<UserCategoryGroup> UserCategoryGroups { get; set; }
        public DbSet<UserPreference> UserPreferences { get; set; }
        public DbSet<UserRecurringBill> UserRecurringBills { get; set; }
        public DbSet<RecurringIncomeSource> RecurringIncomeSources { get; set; }
        public DbSet<RecurringIncomePayout> RecurringIncomePayouts { get; set; }
        public DbSet<AiConversation> AiConversations { get; set; }
        public DbSet<AiMessage> AiMessages { get; set; }
        public DbSet<AiGatewayCredential> AiGatewayCredentials { get; set; }
        public DbSet<AiGatewayModel> AiGatewayModels { get; set; }
        public DbSet<AiGatewayRoute> AiGatewayRoutes { get; set; }
        public DbSet<AiGatewayUsage> AiGatewayUsages { get; set; }
        public DbSet<AiGatewayAttempt> AiGatewayAttempts { get; set; }
        public DbSet<AiGatewayQuotaCounter> AiGatewayQuotaCounters { get; set; }
        public DbSet<AiGatewaySetting> AiGatewaySettings { get; set; }
        public DbSet<RefreshToken> RefreshTokens { get; set; }
        public DbSet<AuditLog> AuditLogs { get; set; }
        public DbSet<Currency> Currencies { get; set; }
        public DbSet<PricingPlan> PricingPlans { get; set; }
        public DbSet<UserSubscription> UserSubscriptions { get; set; }
        public DbSet<PaymentLog> PaymentLogs { get; set; }
        public DbSet<PromoCode> PromoCodes { get; set; }
        public DbSet<FinancialInstitution> FinancialInstitutions { get; set; }
        public DbSet<EmailVerification> EmailVerifications { get; set; }
        public DbSet<PasswordResetVerification> PasswordResetVerifications { get; set; }
        public DbSet<AccountMetalTransaction> AccountMetalTransactions { get; set; }
        public DbSet<AccountMetalValuationSnapshot> AccountMetalValuationSnapshots { get; set; }
        public DbSet<AccountAssetTransaction> AccountAssetTransactions { get; set; }
        public DbSet<CreditCardStatement> CreditCardStatements { get; set; }
        public DbSet<CreditCardInstallmentPlan> CreditCardInstallmentPlans { get; set; }
        public DbSet<CreditCardInstallmentItem> CreditCardInstallmentItems { get; set; }
        public DbSet<CertificatePayout> CertificatePayouts { get; set; }
        public DbSet<CertificateMaturityTransfer> CertificateMaturityTransfers { get; set; }
        public DbSet<CertificateGoalLink> CertificateGoalLinks { get; set; }
        public DbSet<GoldGoalLink> GoldGoalLinks { get; set; }
        public DbSet<SavingsGoal> SavingsGoals { get; set; }
        public DbSet<SavingsGoalTransaction> SavingsGoalTransactions { get; set; }
        public DbSet<PortfolioPosition> PortfolioPositions { get; set; }
        public DbSet<PortfolioTransaction> PortfolioTransactions { get; set; }
        public DbSet<DailyExchangeRateHistory> DailyExchangeRateHistories { get; set; }
        public DbSet<MarketQuoteCache> MarketQuoteCaches { get; set; }
        public DbSet<MarketHistoryPointCache> MarketHistoryPointCaches { get; set; }
        public DbSet<MarketSearchCache> MarketSearchCaches { get; set; }
        public DbSet<MarketProviderQuotaState> MarketProviderQuotaStates { get; set; }
        public DbSet<WealthSnapshot> WealthSnapshots { get; set; }

        public ApplicationDbContext(DbContextOptions<ApplicationDbContext> options) : base(options)
        {
        }

        protected override void OnModelCreating(ModelBuilder builder)
        {
            base.OnModelCreating(builder);

            builder.Entity<EmailVerification>(entity =>
            {
                entity.HasKey(v => v.Email);
                entity.Property(v => v.Email).HasMaxLength(256);
                entity.Property(v => v.CodeHash).HasMaxLength(512);
            });

            builder.Entity<PasswordResetVerification>(entity =>
            {
                entity.HasKey(v => v.Email);
                entity.Property(v => v.Email).HasMaxLength(256);
                entity.Property(v => v.CodeHash).HasMaxLength(512);
                entity.Property(v => v.ResetTokenHash).HasMaxLength(512);
            });

            // Soft-delete query filters
            builder.Entity<WalletTransaction>().HasQueryFilter(t => !t.IsDeleted);
            builder.Entity<WalletTransaction>()
                .HasIndex(t => new { t.UserId, t.Type, t.CreatedAt })
                .HasDatabaseName("IX_WalletTransactions_VoiceHistory");
            builder.Entity<AiGatewayRoute>().HasIndex(r => new { r.Feature, r.PlanId, r.IsEnabled, r.Priority });
            builder.Entity<AiGatewayUsage>().HasIndex(u => new { u.UserId, u.Feature, u.CreatedAt });
            builder.Entity<AiGatewayUsage>()
                .HasIndex(u => new { u.UserId, u.Feature, u.RequestKey })
                .IsUnique()
                .HasFilter("[RequestKey] IS NOT NULL");
            builder.Entity<AiGatewayAttempt>().HasIndex(a => new { a.CreatedAt, a.ModelId });
            builder.Entity<AiGatewayAttempt>().HasIndex(a => new { a.RouteId, a.CreatedAt });
            builder.Entity<AiGatewayQuotaCounter>().HasIndex(c => c.LastReservedAt);
            builder.Entity<AiGatewayAttempt>().Property(a => a.EstimatedCostUsd).HasPrecision(20, 8);
            builder.Entity<AiGatewayModel>().Property(m => m.InputUsdPerMillion).HasPrecision(18, 6);
            builder.Entity<AiGatewayModel>().Property(m => m.OutputUsdPerMillion).HasPrecision(18, 6);
            builder.Entity<AiGatewayRoute>().Property(r => r.GlobalDailyBudgetUsd).HasPrecision(18, 4);
            builder.Entity<Account>().HasQueryFilter(a => !a.IsDeleted);
            builder.Entity<UserRecurringBill>().HasQueryFilter(b => !b.IsDeleted);
            builder.Entity<RecurringIncomeSource>().HasQueryFilter(s => !s.IsDeleted);
            builder.Entity<RecurringIncomePayout>().HasQueryFilter(p => !p.IsDeleted);
            builder.Entity<AccountMetalTransaction>().HasQueryFilter(m => !m.IsDeleted);
            builder.Entity<AccountMetalValuationSnapshot>().HasQueryFilter(s => !s.Account!.IsDeleted);
            builder.Entity<AccountAssetTransaction>().HasQueryFilter(m => !m.IsDeleted);
            builder.Entity<PortfolioPosition>().HasQueryFilter(p => !p.IsDeleted);
            builder.Entity<PortfolioTransaction>().HasQueryFilter(t => !t.IsDeleted);

            // Make PhoneNumber unique
            builder.Entity<ApplicationUser>()
                .HasIndex(u => u.PhoneNumber)
                .IsUnique()
                .HasFilter("[PhoneNumber] IS NOT NULL");

            // Account relationships
            builder.Entity<Account>()
                .HasOne(a => a.Institution)
                .WithMany()
                .HasForeignKey(a => a.InstitutionId)
                .OnDelete(DeleteBehavior.SetNull);

            // Transaction relationships
            builder.Entity<WalletTransaction>()
                .HasOne(wt => wt.Category)
                .WithMany(c => c.Transactions)
                .HasForeignKey(wt => wt.CategoryId)
                .OnDelete(DeleteBehavior.SetNull);

            builder.Entity<WalletTransaction>()
                .HasOne(wt => wt.Account)
                .WithMany(a => a.Transactions)
                .HasForeignKey(wt => wt.AccountId)
                .OnDelete(DeleteBehavior.Restrict);

            builder.Entity<WalletTransaction>()
                .HasOne(wt => wt.ToAccount)
                .WithMany(a => a.TransfersIn)
                .HasForeignKey(wt => wt.ToAccountId)
                .OnDelete(DeleteBehavior.Restrict);

            builder.Entity<WalletTransaction>()
                .HasOne(wt => wt.RecurringBill)
                .WithMany()
                .HasForeignKey(wt => wt.RecurringBillId)
                .OnDelete(DeleteBehavior.SetNull);

            // Metal Transaction relationships
            builder.Entity<AccountMetalTransaction>()
                .HasOne(m => m.Account)
                .WithMany(a => a.MetalTransactions)
                .HasForeignKey(m => m.AccountId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<AccountMetalValuationSnapshot>()
                .HasIndex(s => new { s.AccountId, s.RecordedAt });

            builder.Entity<AccountMetalValuationSnapshot>()
                .HasOne(s => s.Account)
                .WithMany()
                .HasForeignKey(s => s.AccountId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<AccountMetalTransaction>()
                .HasOne(m => m.FinancialAccount)
                .WithMany()
                .HasForeignKey(m => m.FinancialAccountId)
                .OnDelete(DeleteBehavior.Restrict);

            builder.Entity<AccountMetalTransaction>()
                .HasOne(m => m.LinkedWalletTransaction)
                .WithMany()
                .HasForeignKey(m => m.LinkedWalletTransactionId)
                .OnDelete(DeleteBehavior.SetNull);

            // Asset Transaction relationships
            builder.Entity<AccountAssetTransaction>()
                .HasOne(a => a.Account)
                .WithMany(acc => acc.AssetTransactions)
                .HasForeignKey(a => a.AccountId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<AccountAssetTransaction>()
                .HasOne(a => a.FinancialAccount)
                .WithMany()
                .HasForeignKey(a => a.FinancialAccountId)
                .OnDelete(DeleteBehavior.Restrict);

            builder.Entity<AccountAssetTransaction>()
                .HasOne(a => a.LinkedWalletTransaction)
                .WithMany()
                .HasForeignKey(a => a.LinkedWalletTransactionId)
                .OnDelete(DeleteBehavior.SetNull);

            // Category relationships
            builder.Entity<Category>()
                .HasOne(c => c.Group)
                .WithMany(g => g.Categories)
                .HasForeignKey(c => c.GroupId)
                .OnDelete(DeleteBehavior.SetNull);

            // CategoryBudget relationships
            builder.Entity<CategoryBudget>()
                .HasOne(cb => cb.Category)
                .WithMany()
                .HasForeignKey(cb => cb.CategoryId)
                .OnDelete(DeleteBehavior.Cascade);

            // UserRecurringBill relationships
            builder.Entity<UserRecurringBill>()
                .HasOne(b => b.Account)
                .WithMany(a => a.RecurringBills)
                .HasForeignKey(b => b.AccountId)
                .OnDelete(DeleteBehavior.SetNull);

            builder.Entity<UserRecurringBill>()
                .HasOne(b => b.Category)
                .WithMany(c => c.RecurringBills)
                .HasForeignKey(b => b.CategoryId)
                .OnDelete(DeleteBehavior.SetNull);

            // AI Chat relationships
            builder.Entity<AiMessage>()
                .HasOne(m => m.Conversation)
                .WithMany(c => c.Messages)
                .HasForeignKey(m => m.ConversationId)
                .OnDelete(DeleteBehavior.Cascade);

            // RefreshToken relationships
            builder.Entity<RefreshToken>()
                .HasOne(rt => rt.User)
                .WithMany(u => u.RefreshTokens)
                .HasForeignKey(rt => rt.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            // AuditLog
            builder.Entity<AuditLog>()
                .HasOne(al => al.Admin)
                .WithMany()
                .HasForeignKey(al => al.AdminId)
                .OnDelete(DeleteBehavior.SetNull);

            builder.Entity<AuditLog>()
                .HasIndex(al => al.CreatedAt);

            builder.Entity<AuditLog>()
                .HasIndex(al => al.Category);

            // Currency & Budgets precision
            builder.Entity<Currency>()
                .Property(c => c.ExchangeRateToEgp)
                .HasColumnType("decimal(18,4)");

            builder.Entity<CategoryBudget>()
                .Property(cb => cb.BudgetAmount)
                .HasColumnType("decimal(18,2)");

            builder.Entity<UserBudget>()
                .Property(ub => ub.MonthlyBudget)
                .HasColumnType("decimal(18,2)");

            builder.Entity<UserBudget>()
                .Property(ub => ub.Scope)
                .HasMaxLength(20)
                .HasDefaultValue("this_month");

            builder.Entity<GroupBudget>(entity =>
            {
                entity.Property(gb => gb.BudgetAmount).HasColumnType("decimal(18,2)");
                entity.HasOne(gb => gb.UserBudget)
                    .WithMany()
                    .HasForeignKey(gb => gb.UserBudgetId)
                    .OnDelete(DeleteBehavior.Cascade);
                entity.HasOne(gb => gb.Group)
                    .WithMany()
                    .HasForeignKey(gb => gb.GroupId)
                    .OnDelete(DeleteBehavior.Cascade);
                entity.HasIndex(gb => new { gb.UserBudgetId, gb.GroupId }).IsUnique();
            });

            builder.Entity<BudgetBillingCycleRule>(entity =>
            {
                entity.HasIndex(r => new { r.UserId, r.EffectiveFromDate });
            });

            builder.Entity<CreditCardStatement>()
                .HasOne(s => s.Account)
                .WithMany()
                .HasForeignKey(s => s.AccountId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<CreditCardInstallmentPlan>()
                .HasOne(p => p.Account)
                .WithMany()
                .HasForeignKey(p => p.AccountId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<CreditCardInstallmentPlan>()
                .HasOne(p => p.LinkedPurchaseTransaction)
                .WithMany()
                .HasForeignKey(p => p.LinkedPurchaseTransactionId)
                .OnDelete(DeleteBehavior.SetNull);

            builder.Entity<CreditCardInstallmentItem>()
                .HasOne(i => i.Plan)
                .WithMany(p => p.Items)
                .HasForeignKey(i => i.PlanId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<CertificatePayout>()
                .HasOne(p => p.CertificateAccount)
                .WithMany()
                .HasForeignKey(p => p.CertificateAccountId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<CertificatePayout>()
                .HasOne(p => p.DepositAccount)
                .WithMany()
                .HasForeignKey(p => p.DepositAccountId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<CertificatePayout>()
                .HasOne(p => p.WalletTransaction)
                .WithMany()
                .HasForeignKey(p => p.WalletTransactionId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<CertificatePayout>()
                .HasIndex(p => new { p.CertificateAccountId, p.ScheduledDate })
                .IsUnique()
                .HasFilter("[IsDeleted] = 0");

            builder.Entity<CertificateMaturityTransfer>()
                .HasIndex(t => new { t.UserId, t.CertificateAccountId, t.IdempotencyKey })
                .IsUnique();

            builder.Entity<CertificateGoalLink>()
                .HasIndex(l => new { l.UserId, l.CertificateAccountId, l.SavingsGoalId })
                .IsUnique()
                .HasFilter("[SavingsGoalId] IS NOT NULL");

            builder.Entity<CertificateGoalLink>()
                .HasIndex(l => new { l.UserId, l.CertificateAccountId, l.GoalAccountId })
                .IsUnique()
                .HasFilter("[GoalAccountId] IS NOT NULL");

            builder.Entity<GoldGoalLink>()
                .HasIndex(l => new { l.UserId, l.GoldAccountId, l.SavingsGoalId })
                .IsUnique();

            // RecurringIncomeSource & RecurringIncomePayout
            builder.Entity<RecurringIncomeSource>()
                .HasOne(s => s.DepositAccount)
                .WithMany()
                .HasForeignKey(s => s.DepositAccountId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<RecurringIncomeSource>()
                .HasOne(s => s.Category)
                .WithMany()
                .HasForeignKey(s => s.CategoryId)
                .OnDelete(DeleteBehavior.SetNull);

            builder.Entity<RecurringIncomePayout>()
                .HasOne(p => p.RecurringIncomeSource)
                .WithMany(s => s.Payouts)
                .HasForeignKey(p => p.RecurringIncomeSourceId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<RecurringIncomePayout>()
                .HasOne(p => p.WalletTransaction)
                .WithMany()
                .HasForeignKey(p => p.WalletTransactionId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<RecurringIncomePayout>()
                .HasIndex(p => new { p.RecurringIncomeSourceId, p.ScheduledDate })
                .IsUnique()
                .HasFilter("[IsDeleted] = 0");

            // Portfolio Positions & Transactions
            builder.Entity<PortfolioPosition>()
                .HasOne(p => p.PortfolioAccount)
                .WithMany()
                .HasForeignKey(p => p.PortfolioAccountId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<PortfolioPosition>()
                .HasIndex(p => new { p.PortfolioAccountId, p.Symbol });

            builder.Entity<PortfolioTransaction>()
                .HasOne(t => t.PortfolioAccount)
                .WithMany()
                .HasForeignKey(t => t.PortfolioAccountId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<PortfolioTransaction>()
                .HasOne(t => t.Position)
                .WithMany(p => p.Transactions)
                .HasForeignKey(t => t.PositionId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<PortfolioTransaction>()
                .HasOne(t => t.FundingAccount)
                .WithMany()
                .HasForeignKey(t => t.FundingAccountId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<PortfolioTransaction>()
                .HasOne(t => t.WalletTransaction)
                .WithMany()
                .HasForeignKey(t => t.WalletTransactionId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<DailyExchangeRateHistory>()
                .HasIndex(h => new { h.CurrencyCode, h.RateDate })
                .IsUnique();

            builder.Entity<MarketQuoteCache>()
                .HasIndex(q => q.CacheKey)
                .IsUnique();

            builder.Entity<MarketHistoryPointCache>()
                .HasIndex(h => new { h.SeriesKey, h.PointDateUtc })
                .IsUnique();

            builder.Entity<MarketSearchCache>()
                .HasIndex(s => s.CacheKey)
                .IsUnique();

            builder.Entity<MarketProviderQuotaState>()
                .HasIndex(q => q.Provider)
                .IsUnique();

            builder.Entity<WealthSnapshot>()
                .HasIndex(s => new { s.UserId, s.SnapshotDate })
                .IsUnique();

            builder.Entity<SavingsGoalTransaction>()
                .HasOne(t => t.SavingsGoal)
                .WithMany()
                .HasForeignKey(t => t.SavingsGoalId)
                .OnDelete(DeleteBehavior.Cascade);

            builder.Entity<SavingsGoalTransaction>()
                .HasOne(t => t.SourceAccount)
                .WithMany()
                .HasForeignKey(t => t.SourceAccountId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<SavingsGoalTransaction>()
                .HasOne(t => t.Category)
                .WithMany()
                .HasForeignKey(t => t.CategoryId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<SavingsGoalTransaction>()
                .HasOne(t => t.WalletTransaction)
                .WithMany()
                .HasForeignKey(t => t.WalletTransactionId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<SavingsGoalTransaction>()
                .HasOne(t => t.SecondaryWalletTransaction)
                .WithMany()
                .HasForeignKey(t => t.SecondaryWalletTransactionId)
                .OnDelete(DeleteBehavior.NoAction);

            builder.Entity<SavingsGoalTransaction>()
                .HasIndex(t => new { t.UserId, t.SavingsGoalId, t.IdempotencyKey })
                .IsUnique()
                .HasFilter("[IdempotencyKey] IS NOT NULL AND [IsDeleted] = 0");
        }
    }
}
