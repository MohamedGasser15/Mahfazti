using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Api.Services
{
    public class AssetValuationReminderBackgroundService : BackgroundService
    {
        private readonly IServiceScopeFactory _scopeFactory;
        private readonly ILogger<AssetValuationReminderBackgroundService> _logger;

        public AssetValuationReminderBackgroundService(
            IServiceScopeFactory scopeFactory,
            ILogger<AssetValuationReminderBackgroundService> logger)
        {
            _scopeFactory = scopeFactory;
            _logger = logger;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            try
            {
                await Task.Delay(TimeSpan.FromSeconds(30), stoppingToken);
                using var timer = new PeriodicTimer(TimeSpan.FromHours(24));
                do
                {
                    await SendDueRemindersAsync(stoppingToken);
                }
                while (await timer.WaitForNextTickAsync(stoppingToken));
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                // Normal shutdown.
            }
        }

        public static DateTime? NextReminderAt(Account account)
        {
            var months = account.ReminderFrequency switch
            {
                "monthly" => 1,
                "3_months" => 3,
                "6_months" => 6,
                _ => 0
            };
            if (months == 0 || account.IsDeleted || account.Status != "active" ||
                account.Type != "investment") return null;

            var anchor = account.LastValuationDate ?? account.CreatedAt;
            if (account.AssetReminderConfiguredAt.HasValue && account.AssetReminderConfiguredAt.Value > anchor)
                anchor = account.AssetReminderConfiguredAt.Value;
            if (account.LastAssetReminderSentAt.HasValue && account.LastAssetReminderSentAt.Value > anchor)
                anchor = account.LastAssetReminderSentAt.Value;
            return anchor.AddMonths(months);
        }

        public async Task<int> SendDueRemindersAsync(CancellationToken token = default)
        {
            var sentCount = 0;
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var accounts = scope.ServiceProvider.GetRequiredService<IRepository<Account>>();
                var notifications = scope.ServiceProvider.GetRequiredService<IFirebaseNotificationService>();
                var candidates = await accounts.GetAllAsync(
                    a => !a.IsDeleted && a.Type == "investment" &&
                         a.ReminderFrequency != null && a.ReminderFrequency != "never",
                    isTracking: true,
                    cancellationToken: token);
                var now = DateTime.UtcNow;

                foreach (var account in candidates.Where(a => NextReminderAt(a) <= now))
                {
                    token.ThrowIfCancellationRequested();
                    try
                    {
                        var sent = await notifications.SendToUserAsync(
                            account.UserId,
                            "Update your asset value",
                            $"What is {account.Name} worth now? Record its current value in Mahfazti.",
                            new Dictionary<string, string>
                            {
                                ["type"] = "asset_valuation_reminder",
                                ["accountId"] = account.Id.ToString()
                            });
                        if (!sent) continue;
                        account.LastAssetReminderSentAt = now;
                        await accounts.UpdateAsync(account);
                        await accounts.SaveAsync();
                        sentCount++;
                    }
                    catch (Exception ex) when (!token.IsCancellationRequested)
                    {
                        _logger.LogError(ex, "Could not send asset valuation reminder for account {AccountId}", account.Id);
                    }
                }
            }
            catch (Exception ex) when (!token.IsCancellationRequested)
            {
                _logger.LogError(ex, "Scheduled asset valuation reminders failed");
            }
            return sentCount;
        }
    }
}
