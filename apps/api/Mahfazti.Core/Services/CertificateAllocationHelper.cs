using System;
using System.Collections.Generic;
using System.Linq;

namespace Mahfazti.Core.Services
{
    public static class CertificateAllocationHelper
    {
        public static int GetMinorUnitDecimals(string? currency)
        {
            var c = (currency ?? "EGP").Trim().ToUpperInvariant();
            return c switch
            {
                "KWD" or "BHD" or "OMR" or "JOD" => 3,
                "JPY" or "KRW" => 0,
                _ => 2
            };
        }

        /// <summary>
        /// Distributes <paramref name="principal"/> across <paramref name="orderedGoalIds"/>
        /// in integer smallest-currency units so the sum of shares equals <paramref name="principal"/>
        /// exactly (e.g. 0.01 across 2 goals => 0.01 + 0.00, never 0.02).
        /// </summary>
        public static Dictionary<int, decimal> DistributePrincipalAcrossGoals(
            decimal principal,
            string? currency,
            IReadOnlyList<int> orderedGoalIds)
        {
            var result = new Dictionary<int, decimal>();
            if (orderedGoalIds.Count == 0) return result;

            int decimals = GetMinorUnitDecimals(currency);
            decimal factor = (decimal)Math.Pow(10, decimals);
            long totalMinor = (long)Math.Round(Math.Max(0m, principal) * factor, MidpointRounding.AwayFromZero);

            var sorted = orderedGoalIds.Distinct().OrderBy(id => id).ToList();
            int n = sorted.Count;
            long baseMinor = totalMinor / n;
            long remainder = totalMinor % n;

            for (int i = 0; i < n; i++)
            {
                long shareMinor = baseMinor + (i < remainder ? 1L : 0L);
                result[sorted[i]] = shareMinor / factor;
            }
            return result;
        }
    }
}
