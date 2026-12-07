using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace Mahfazti.Core.Entities
{
    public class GroupBudget
    {
        public int Id { get; set; }
        public int UserBudgetId { get; set; }

        [Required]
        [MaxLength(60)]
        public string GroupId { get; set; } = string.Empty;

        [Column(TypeName = "decimal(18,2)")]
        public decimal BudgetAmount { get; set; }

        public UserBudget UserBudget { get; set; } = null!;
        public UserCategoryGroup Group { get; set; } = null!;
    }
}
