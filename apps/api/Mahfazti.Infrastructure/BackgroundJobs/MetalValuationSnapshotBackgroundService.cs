using System;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Infrastructure.BackgroundJobs
{
    public class MetalValuationSnapshotBackgroundService : BackgroundService
    {
        private readonly IServiceScopeFactory _scopeFactory;
        private readonly ILogger<MetalValuationSnapshotBackgroundService> _logger;

        public MetalValuationSnapshotBackgroundService(
            IServiceScopeFactory scopeFactory,
            ILogger<MetalValuationSnapshotBackgroundService> logger)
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
                    await RecordForAllMetalOwnersAsync(stoppingToken);
                }
                while (await timer.WaitForNextTickAsync(stoppingToken));
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                // Normal shutdown.
            }
        }

        private async Task RecordForAllMetalOwnersAsync(CancellationToken token)
        {
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var accounts = scope.ServiceProvider.GetRequiredService<IRepository<Account>>();
                var owners = (await accounts.GetAllAsync(
                        a => !a.IsDeleted && (a.Type == "gold" || a.Type == "silver"),
                        cancellationToken: token))
                    .Select(a => a.UserId).Distinct().ToList();

                foreach (var userId in owners)
                {
                    token.ThrowIfCancellationRequested();
                    try
                    {
                        using var userScope = _scopeFactory.CreateScope();
                        var accountService = userScope.ServiceProvider.GetRequiredService<IAccountService>();
                        await accountService.GetAccountsAsync(userId);
                    }
                    catch (Exception ex) when (!token.IsCancellationRequested)
                    {
                        _logger.LogError(ex, "Could not record metal valuations for user {UserId}", userId);
                    }
                }
            }
            catch (Exception ex) when (!token.IsCancellationRequested)
            {
                _logger.LogError(ex, "Scheduled metal valuation snapshot failed");
            }
        }
    }
}
