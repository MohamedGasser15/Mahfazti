

namespace Mahfazti.Core.DTOs.Category
{
    public class CreateCategoryDto
    {
        public string NameAr { get; set; } = string.Empty;
        public string NameEn { get; set; } = string.Empty;
        public string? Icon { get; set; }
        public string? Keywords { get; set; }
    }
}
