using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.DTOs
{
    public class CreateRecurringIncomeDto
    {
        [Required]
        [MaxLength(150)]
        public string Name { get; set; } = string.Empty;

        public int IconCode { get; set; } = 0;

        [Range(0.01, double.MaxValue)]
        public decimal ExpectedAmount { get; set; }

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        public int? CategoryId { get; set; }

        [Required]
        public int DepositAccountId { get; set; }

        /// <summary>
        /// weekly | monthly | quarterly | yearly | custom
        /// </summary>
        [Required]
        [MaxLength(30)]
        public string Frequency { get; set; } = "monthly";

        public int? CustomInterval { get; set; }

        [MaxLength(20)]
        public string? CustomUnit { get; set; }

        [Required]
        public DateTime NextExpectedDate { get; set; }

        /// <summary>
        /// manual | auto
        /// </summary>
        [MaxLength(20)]
        public string RecordingMode { get; set; } = "manual";

        [MaxLength(500)]
        public string? Notes { get; set; }

        /// <summary>
        /// When true ("Save & record today's payment"), records an immediate income transaction.
        /// </summary>
        public bool RecordTodayPayment { get; set; } = false;

        public decimal? TodayPaymentAmount { get; set; }

        public DateTime? TodayPaymentDate { get; set; }

        public decimal? ExchangeRate { get; set; }
    }

    public class UpdateRecurringIncomeDto
    {
        [Required]
        [MaxLength(150)]
        public string Name { get; set; } = string.Empty;

        public int IconCode { get; set; } = 0;

        [Range(0.01, double.MaxValue)]
        public decimal ExpectedAmount { get; set; }

        [Required]
        [MaxLength(10)]
        public string Currency { get; set; } = "EGP";

        public int? CategoryId { get; set; }

        [Required]
        public int DepositAccountId { get; set; }

        [Required]
        [MaxLength(30)]
        public string Frequency { get; set; } = "monthly";

        public int? CustomInterval { get; set; }

        [MaxLength(20)]
        public string? CustomUnit { get; set; }

        [Required]
        public DateTime NextExpectedDate { get; set; }

        [MaxLength(20)]
        public string RecordingMode { get; set; } = "manual";

        [MaxLength(500)]
        public string? Notes { get; set; }
    }

    public class ToggleRecurringIncomeStatusDto
    {
        public bool IsActive { get; set; }
    }

    public class RecordRecurringIncomePaymentDto
    {
        [Range(0.01, double.MaxValue)]
        public decimal ActualAmount { get; set; }

        public DateTime? PaymentDate { get; set; }

        public decimal? ExchangeRate { get; set; }

        [MaxLength(500)]
        public string? Notes { get; set; }
    }

    public class RecurringIncomePayoutDto
    {
        public int Id { get; set; }
        public int RecurringIncomeSourceId { get; set; }
        public DateTime ScheduledDate { get; set; }
        public DateTime RecordedDate { get; set; }
        public decimal SourceAmount { get; set; }
        public decimal CreditedAmount { get; set; }
        public decimal ExchangeRate { get; set; }
        public int WalletTransactionId { get; set; }
        public string RecordingType { get; set; } = "manual";
    }

    public class RecurringIncomeSourceDto
    {
        public int Id { get; set; }
        public string Name { get; set; } = string.Empty;
        public int IconCode { get; set; }
        public decimal ExpectedAmount { get; set; }
        public string Currency { get; set; } = "EGP";
        public int? CategoryId { get; set; }
        public string? CategoryNameAr { get; set; }
        public string? CategoryNameEn { get; set; }
        public int DepositAccountId { get; set; }
        public string? DepositAccountName { get; set; }
        public string? DepositAccountCurrency { get; set; }
        public string Frequency { get; set; } = "monthly";
        public int? CustomInterval { get; set; }
        public string? CustomUnit { get; set; }
        public DateTime NextExpectedDate { get; set; }
        public string RecordingMode { get; set; } = "manual";
        public string? Notes { get; set; }
        public bool IsActive { get; set; }
        public DateTime? LastPayoutDate { get; set; }
        public decimal? LastPayoutAmount { get; set; }
        public string? LastPayoutType { get; set; }
        public List<RecurringIncomePayoutDto> RecentPayouts { get; set; } = new();
    }

    public class RecurringIncomeOverviewDto
    {
        public decimal ExpectedEachMonth { get; set; }
        public decimal ReceivedThisCycle { get; set; }
        public decimal SpentThisCycle { get; set; }
        public string BaseCurrency { get; set; } = "EGP";
        public int LegacyRecurringCount { get; set; }
        public List<RecurringIncomeSourceDto> Sources { get; set; } = new();
    }
}
