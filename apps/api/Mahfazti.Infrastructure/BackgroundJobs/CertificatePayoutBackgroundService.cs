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
    /// Periodically processes due certificate auto-add income payouts.
    /// Idempotent via CertificatePayouts unique index on (CertificateAccountId, ScheduledDate).
    /// </summary>
    public class CertificatePayoutBackgroundService : BackgroundService
    {
        private readonly IServiceProvider _serviceProvider;
        private readonly ILogger<CertificatePayoutBackgroundService> _logger;
        private static readonly TimeSpan Interval = TimeSpan.FromHours(1);

        public CertificatePayoutBackgroundService(
            IServiceProvider serviceProvider,
            ILogger<CertificatePayoutBackgroundService> logger)
        {
            _serviceProvider = serviceProvider;
            _logger = logger;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            try
            {
                await Task.Delay(TimeSpan.FromSeconds(10), stoppingToken);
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
                    var certService = scope.ServiceProvider.GetRequiredService<ICertificateService>();
                    var count = await certService.ProcessDueAutoPayoutsAsync(DateTime.UtcNow);
                    if (count > 0)
                    {
                        _logger.LogInformation("Processed {Count} due certificate auto-payout(s).", count);
                    }
                }
                catch (Exception ex) when (ex is not OperationCanceledException)
                {
                    _logger.LogError(ex, "Error processing due certificate auto-payouts.");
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
