namespace Mahfazti.Core.DTOs.Budget
{
    public class UpdateBillingCycleDto
    {
        public int StartDay { get; set; } = 1;
        public bool StartNow { get; set; }
        public int? TzOffsetMinutes { get; set; }
    }

    public class BillingCyclePreviewDto
    {
        public int StartDay { get; set; } = 1;
        public DateTime CurrentPeriodStart { get; set; }
        public DateTime CurrentPeriodEnd { get; set; }
        public DateTime NextPeriodStart { get; set; }
        public DateTime NextPeriodEnd { get; set; }
        public int? PendingStartDay { get; set; }
        public DateTime? PendingEffectiveFrom { get; set; }
    }
}
