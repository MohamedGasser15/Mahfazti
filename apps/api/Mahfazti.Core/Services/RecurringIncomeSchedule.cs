using System;

namespace Mahfazti.Core.Services
{
    /// <summary>
    /// Deterministic calendar-date scheduling helper for recurring income sources.
    /// Avoids UTC timezone day-shift bugs and preserves end-of-month / leap-year anchors.
    /// </summary>
    public static class RecurringIncomeSchedule
    {
        public static DateTime NormalizeCalendarDate(DateTime dt) =>
            new DateTime(dt.Year, dt.Month, dt.Day, 0, 0, 0, DateTimeKind.Utc);

        public static string NormalizeFrequency(string? frequency)
        {
            var f = (frequency ?? "monthly").Trim().ToLowerInvariant();
            return f switch
            {
                "weekly" or "monthly" or "quarterly" or "yearly" or "custom" => f,
                _ => throw new ArgumentException($"Unsupported frequency '{frequency}'. Expected weekly, monthly, quarterly, yearly, or custom.")
            };
        }

        public static (int? Interval, string? Unit) ValidateCustom(string frequency, int? customInterval, string? customUnit)
        {
            if (frequency != "custom")
            {
                return (null, null);
            }

            if (!customInterval.HasValue || customInterval.Value < 1 || customInterval.Value > 3650)
            {
                throw new ArgumentException("Custom interval must be between 1 and 3650.");
            }

            var unit = (customUnit ?? string.Empty).Trim().ToLowerInvariant();
            if (unit is not ("days" or "weeks" or "months" or "years"))
            {
                throw new ArgumentException("Custom unit must be days, weeks, months, or years.");
            }

            return (customInterval.Value, unit);
        }

        public static DateTime AdvanceNextDate(
            DateTime current,
            string frequency,
            int anchorDay,
            int? customInterval = null,
            string? customUnit = null)
        {
            var normalized = NormalizeCalendarDate(current);
            var safeAnchor = Math.Clamp(anchorDay > 0 ? anchorDay : normalized.Day, 1, 31);

            return frequency switch
            {
                "weekly" => normalized.AddDays(7),
                "monthly" => AddMonthsAnchored(normalized, 1, safeAnchor),
                "quarterly" => AddMonthsAnchored(normalized, 3, safeAnchor),
                "yearly" => AddMonthsAnchored(normalized, 12, safeAnchor),
                "custom" => AdvanceCustom(normalized, safeAnchor, customInterval, customUnit),
                _ => throw new ArgumentException($"Unsupported frequency '{frequency}'.")
            };
        }

        private static DateTime AdvanceCustom(DateTime current, int anchorDay, int? interval, string? unit)
        {
            var (validInterval, validUnit) = ValidateCustom("custom", interval, unit);
            var step = validInterval!.Value;
            return validUnit switch
            {
                "days" => current.AddDays(step),
                "weeks" => current.AddDays(step * 7),
                "months" => AddMonthsAnchored(current, step, anchorDay),
                "years" => AddMonthsAnchored(current, step * 12, anchorDay),
                _ => throw new ArgumentException($"Unsupported custom unit '{unit}'.")
            };
        }

        private static DateTime AddMonthsAnchored(DateTime date, int months, int anchorDay)
        {
            var targetMonthStart = new DateTime(date.Year, date.Month, 1, 0, 0, 0, DateTimeKind.Utc).AddMonths(months);
            var maxDay = DateTime.DaysInMonth(targetMonthStart.Year, targetMonthStart.Month);
            var targetDay = Math.Min(anchorDay, maxDay);
            return new DateTime(targetMonthStart.Year, targetMonthStart.Month, targetDay, 0, 0, 0, DateTimeKind.Utc);
        }

        /// <summary>
        /// Normalizes expected amount to an approximate monthly figure for the overview header.
        /// </summary>
        public static decimal ToMonthlyEquivalent(decimal amount, string frequency, int? customInterval, string? customUnit)
        {
            if (amount <= 0m) return 0m;
            return frequency switch
            {
                "weekly" => Math.Round(amount * 52m / 12m, 2, MidpointRounding.AwayFromZero),
                "monthly" => amount,
                "quarterly" => Math.Round(amount / 3m, 2, MidpointRounding.AwayFromZero),
                "yearly" => Math.Round(amount / 12m, 2, MidpointRounding.AwayFromZero),
                "custom" when customInterval.HasValue && customInterval.Value > 0 => customUnit switch
                {
                    "days" => Math.Round(amount * 30m / customInterval.Value, 2, MidpointRounding.AwayFromZero),
                    "weeks" => Math.Round(amount * 52m / (12m * customInterval.Value), 2, MidpointRounding.AwayFromZero),
                    "months" => Math.Round(amount / customInterval.Value, 2, MidpointRounding.AwayFromZero),
                    "years" => Math.Round(amount / (12m * customInterval.Value), 2, MidpointRounding.AwayFromZero),
                    _ => amount
                },
                _ => amount
            };
        }
    }
}
