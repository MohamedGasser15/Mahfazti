namespace Mahfazti.Core.DTOs.Budget
{
    public class GroupBudgetDto
    {
        public int Id { get; set; }
        public string GroupId { get; set; } = string.Empty;
        public string GroupName { get; set; } = string.Empty;
        public decimal BudgetAmount { get; set; }
        public decimal Spent { get; set; }
        public int ColorValue { get; set; }
        public int IconIndex { get; set; }
        public List<int> CategoryIds { get; set; } = new();
    }
}
