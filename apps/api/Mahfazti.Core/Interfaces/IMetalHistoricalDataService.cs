using System;
using System.Collections.Generic;
using System.Threading.Tasks;

namespace Mahfazti.Core.Interfaces
{
    public record MetalHistoricalPricePoint(DateTime Date, decimal UsdPerOunce, decimal UsdToCurrency);

    public interface IMetalHistoricalDataService
    {
        Task<IReadOnlyList<MetalHistoricalPricePoint>> GetPricesAsync(string metalType, string currency, DateTime from);
        Task<decimal?> GetPricePerGramOnDateAsync(string metalType, string karat, string currency, DateTime date);
    }
}
