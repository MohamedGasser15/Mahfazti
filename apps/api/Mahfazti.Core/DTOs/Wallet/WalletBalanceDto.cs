using System.Collections.Generic;

namespace Mahfazti.Core.DTOs.Wallet
{
    public class WalletBalanceDto
    {
        public decimal TotalBalance { get; set; }
        public decimal TotalDeposits { get; set; }
        public decimal TotalWithdrawals { get; set; }
        public string BaseCurrency { get; set; } = "EGP";
        public string ConversionStatus { get; set; } = "complete";
        public List<string> UnconvertedCurrencies { get; set; } = new();
        public Dictionary<string, decimal> BalancesByCurrency { get; set; } = new();
    }
}