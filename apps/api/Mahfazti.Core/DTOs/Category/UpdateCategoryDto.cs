

namespace Mahfazti.Core.DTOs.Category
{
    public class UpdateCategoryDto
    {
        public int Id { get; set; }
        public string NameAr { get; set; } = string.Empty;
        public string NameEn { get; set; } = string.Empty;
        public string? Icon { get; set; }
        public string? Keywords { get; set; }
    }
}
