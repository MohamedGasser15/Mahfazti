using System;
using System.ComponentModel.DataAnnotations;

namespace Mahfazti.Core.DTOs.Wallet
{
    public class UpdateBalanceAdjustmentMetadataDto
    {
        [Required]
        [StringLength(200, MinimumLength = 1)]
        public string Title { get; set; } = string.Empty;

        [StringLength(1000)]
        public string? Description { get; set; }

        [Required]
        public DateTime TransactionDate { get; set; }
    }
}
