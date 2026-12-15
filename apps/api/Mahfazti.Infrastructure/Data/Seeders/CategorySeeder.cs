using Microsoft.EntityFrameworkCore;
using Mahfazti.Core.Entities;

namespace Mahfazti.Infrastructure.Data.Seeders
{
    public static class CategorySeeder
    {
        public static async Task SeedAsync(ApplicationDbContext context)
        {
            if (await context.Categories.AnyAsync()) return;

            var categories = new List<Category>
        {
            new() { NameAr = "طعام ومشروبات",           NameEn = "Food & Dining",             Icon = "utensils" },
            new() { NameAr = "مواصلات ووقود",           NameEn = "Transport & Fuel",          Icon = "car" },
            new() { NameAr = "تسوق ومشتريات",           NameEn = "Shopping & Retail",         Icon = "shopping-bag" },
            new() { NameAr = "ترفيه وأنشطة",            NameEn = "Entertainment & Leisure",   Icon = "sparkles" },
            new() { NameAr = "صحة ورعاية طبية",         NameEn = "Health & Wellness",         Icon = "activity" },
            new() { NameAr = "فواتير واشتراكات",        NameEn = "Bills & Utilities",         Icon = "receipt" },
            new() { NameAr = "تعليم وتطوير",            NameEn = "Education & Learning",      Icon = "graduation-cap" },
            new() { NameAr = "راتب شهري",               NameEn = "Monthly Salary",            Icon = "wallet" },
            new() { NameAr = "مكافآت وحوافز",           NameEn = "Bonuses & Rewards",         Icon = "gift" },
            new() { NameAr = "استثمارات وإيرادات",      NameEn = "Investments & Extra Income", Icon = "trending-up" },
            new() { NameAr = "نفقات متنوعة أخرى",       NameEn = "General & Miscellaneous",   Icon = "tag" },
        };

            await context.Categories.AddRangeAsync(categories);
            await context.SaveChangesAsync();
        }
    }
}
