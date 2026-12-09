using System;
using System.Threading;
using System.Threading.Tasks;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Infrastructure.BackgroundJobs
{
    /// <summary>
    /// Periodically processes due auto-add recurring income sources.
    /// Idempotent via RecurringIncomePayouts unique index on (RecurringIncomeSourceId, ScheduledDate).
    /// </summary>
    public class RecurringIncomeBackgroundService : BackgroundService
    {
        private readonly IServiceProvider _serviceProvider;
        private readonly ILogger<RecurringIncomeBackgroundService> _logger;
        private static readonly TimeSpan Interval = TimeSpan.FromHours(1);

        public RecurringIncomeBackgroundService(
            IServiceProvider serviceProvider,
            ILogger<RecurringIncomeBackgroundService> logger)
        {
            _serviceProvider = serviceProvider;
            _logger = logger;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            try
            {
                await Task.Delay(TimeSpan.FromSeconds(15), stoppingToken);
            }
            catch (OperationCanceledException)
            {
                return;
            }

            while (!stoppingToken.IsCancellationRequested)
            {
                try
                {
                    using var scope = _serviceProvider.CreateScope();
                    var service = scope.ServiceProvider.GetRequiredService<IRecurringIncomeService>();
                    var count = await service.ProcessDueAutoPayoutsAsync(DateTime.UtcNow);
                    if (count > 0)
                    {
                        _logger.LogInformation("Processed {Count} due auto-add recurring income payout(s).", count);
                    }
                }
                catch (Exception ex) when (ex is not OperationCanceledException)
                {
                    _logger.LogError(ex, "Error processing due auto-add recurring income payouts.");
                }

                try
                {
                    await Task.Delay(Interval, stoppingToken);
                }
                catch (OperationCanceledException)
                {
                    break;
                }
            }
        }
    }
}
