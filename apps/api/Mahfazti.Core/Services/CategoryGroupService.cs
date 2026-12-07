using System;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.Extensions.Logging;
using Mahfazti.Core.DTOs.CategoryGroups;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Core.Services
{
    public class CategoryGroupService : ICategoryGroupService
    {
        private readonly IRepository<UserCategoryGroup> _groupRepo;
        private readonly IRepository<Category> _categoryRepo;
        private readonly IRepository<UserPreference>? _preferenceRepo;
        private readonly ICategoryService? _categoryService;
        private static readonly ConcurrentDictionary<string, SemaphoreSlim> SeedLocks = new();
        private const int DefaultGroupsVersion = 1;
        private readonly ILogger<CategoryGroupService> _logger;

        public CategoryGroupService(
            IRepository<UserCategoryGroup> groupRepo,
            IRepository<Category> categoryRepo,
            ILogger<CategoryGroupService> logger,
            IRepository<UserPreference>? preferenceRepo = null,
            ICategoryService? categoryService = null)
        {
            _groupRepo = groupRepo;
            _categoryRepo = categoryRepo;
            _logger = logger;
            _preferenceRepo = preferenceRepo;
            _categoryService = categoryService;
        }

        public async Task<List<CategoryGroupDto>> GetGroupsAsync(string userId)
        {
            await EnsureDefaultGroupsForUserAsync(userId);
            var groups = await _groupRepo.GetAllAsync(
                filter: g => g.UserId == userId,
                includeProperties: "Categories",
                orderBy: q => q.OrderBy(g => g.DisplayOrder).ThenBy(g => g.CreatedAt),
                isTracking: false
            );

            return groups.Select(g => new CategoryGroupDto
            {
                Id = g.Id,
                Name = g.Name,
                ColorValue = g.ColorValue,
                IconIndex = g.IconIndex,
                DisplayOrder = g.DisplayOrder,
                CreatedAt = g.CreatedAt,
                CategoriesCount = g.Categories?.Count ?? 0,
                CategoryIds = g.Categories?.Select(c => c.Id).ToList() ?? new List<int>()
            }).ToList();
        }

        public async Task<CategoryGroupDto> CreateGroupAsync(string userId, CreateCategoryGroupDto dto)
        {
            var entity = new UserCategoryGroup
            {
                Id = !string.IsNullOrWhiteSpace(dto.Id) ? dto.Id : Guid.NewGuid().ToString(),
                UserId = userId,
                Name = dto.Name.Trim(),
                ColorValue = dto.ColorValue,
                IconIndex = dto.IconIndex,
                DisplayOrder = dto.DisplayOrder,
                CreatedAt = DateTime.UtcNow
            };

            await _groupRepo.CreateAsync(entity);
            await _groupRepo.SaveAsync();

            return new CategoryGroupDto
            {
                Id = entity.Id,
                Name = entity.Name,
                ColorValue = entity.ColorValue,
                IconIndex = entity.IconIndex,
                DisplayOrder = entity.DisplayOrder,
                CreatedAt = entity.CreatedAt,
                CategoriesCount = 0,
                CategoryIds = new List<int>()
            };
        }

        public async Task<CategoryGroupDto?> UpdateGroupAsync(string id, string userId, UpdateCategoryGroupDto dto)
        {
            var entity = await _groupRepo.GetAsync(g => g.Id == id && g.UserId == userId, includeProperties: "Categories", isTracking: true);
            if (entity == null) return null;

            entity.Name = dto.Name.Trim();
            entity.ColorValue = dto.ColorValue;
            entity.IconIndex = dto.IconIndex;
            entity.DisplayOrder = dto.DisplayOrder;
            entity.UpdatedAt = DateTime.UtcNow;

            await _groupRepo.UpdateAsync(entity);
            await _groupRepo.SaveAsync();

            return new CategoryGroupDto
            {
                Id = entity.Id,
                Name = entity.Name,
                ColorValue = entity.ColorValue,
                IconIndex = entity.IconIndex,
                DisplayOrder = entity.DisplayOrder,
                CreatedAt = entity.CreatedAt,
                CategoriesCount = entity.Categories?.Count ?? 0,
                CategoryIds = entity.Categories?.Select(c => c.Id).ToList() ?? new List<int>()
            };
        }

        public async Task<bool> DeleteGroupAsync(string id, string userId)
        {
            var entity = await _groupRepo.GetAsync(g => g.Id == id && g.UserId == userId, isTracking: true);
            if (entity == null) return false;

            // Unlink any categories assigned to this group
            var linkedCategories = await _categoryRepo.GetAllAsync(c => c.GroupId == id, isTracking: true);
            foreach (var cat in linkedCategories)
            {
                cat.GroupId = null;
                await _categoryRepo.UpdateAsync(cat);
            }

            await _groupRepo.DeleteAsync(entity);
            await _groupRepo.SaveAsync();
            return true;
        }

        public async Task<bool> AssignCategoryToGroupAsync(string userId, AssignCategoryGroupDto dto)
        {
            var category = await _categoryRepo.GetAsync(
                c => c.Id == dto.CategoryId && (c.UserId == null || c.UserId == userId),
                isTracking: true);
            if (category == null) return false;

            if (!string.IsNullOrEmpty(dto.GroupId))
            {
                var groupExists = await _groupRepo.AnyAsync(g => g.Id == dto.GroupId && g.UserId == userId);
                if (!groupExists) return false;
            }

            category.GroupId = dto.GroupId;
            category.UpdatedAt = DateTime.UtcNow;

            await _categoryRepo.UpdateAsync(category);
            await _categoryRepo.SaveAsync();
            return true;
        }

        public async Task<Dictionary<int, string>> GetCategoryGroupMappingsAsync(string userId)
        {
            await EnsureDefaultGroupsForUserAsync(userId);
            var groups = await _groupRepo.GetAllAsync(g => g.UserId == userId, includeProperties: "Categories", isTracking: false);
            var mappings = new Dictionary<int, string>();

            foreach (var g in groups)
            {
                if (g.Categories != null)
                {
                    foreach (var c in g.Categories)
                    {
                        mappings[c.Id] = g.Id;
                    }
                }
            }

            return mappings;
        }

        public async Task EnsureDefaultGroupsForUserAsync(string userId)
        {
            if (string.IsNullOrWhiteSpace(userId)) return;

            var seedLock = SeedLocks.GetOrAdd(userId, _ => new SemaphoreSlim(1, 1));
            await seedLock.WaitAsync();
            try
            {
                if (_categoryService != null)
                    await _categoryService.SeedDefaultCategoriesForUserAsync(userId);
                var preference = _preferenceRepo == null
                    ? null
                    : await _preferenceRepo.GetAsync(p => p.UserId == userId, isTracking: true);
                if (preference?.DefaultBudgetGroupsVersion >= DefaultGroupsVersion) return;

                var userCategories = (await _categoryRepo.GetAllAsync(
                    c => c.UserId == userId && c.IsActive && c.Type != "Income",
                    isTracking: true
                ))?.ToList() ?? new List<Category>();
                if (userCategories.Count == 0) return;

                var existingGroups = (await _groupRepo.GetAllAsync(g => g.UserId == userId))?.ToList()
                    ?? new List<UserCategoryGroup>();
                var defaultGroupDefs = new List<(string Key, string Name, int ColorValue, int IconIndex, int Order, string[] CategoryNamesEn)>
                {
                    ("food_drinks", "Food & Drinks", unchecked((int)0xFFF97316), 0, 1, new[] { "Food & Dining", "Coffee", "Groceries", "Restaurants", "Delivery" }),
                    ("transport", "Transport", unchecked((int)0xFF3B82F6), 3, 2, new[] { "Transport & Fuel", "Fuel", "Car Care", "Transportation" }),
                    ("bills", "Bills & Utilities", unchecked((int)0xFF6366F1), 4, 3, new[] { "Bills & Utilities" }),
                    ("lifestyle", "Shopping & Leisure", unchecked((int)0xFFA855F7), 1, 4, new[] { "Shopping & Retail", "Entertainment & Leisure" }),
                    ("health_edu", "Health & Education", unchecked((int)0xFF10B981), 6, 5, new[] { "Health & Wellness", "Education & Learning" }),
                };

                foreach (var def in defaultGroupDefs)
                {
                    // Existing assignments always win. Only attach ungrouped known defaults.
                    var matchingCats = userCategories
                        .Where(c => c.GroupId == null &&
                                    def.CategoryNamesEn.Any(n => string.Equals(n, c.NameEn, StringComparison.OrdinalIgnoreCase)))
                        .ToList();
                    if (matchingCats.Count == 0) continue;

                    var groupId = $"grp_{userId}_{def.Key}";
                    var group = existingGroups.FirstOrDefault(g =>
                        g.Id == groupId || string.Equals(g.Name, def.Name, StringComparison.OrdinalIgnoreCase));
                    if (group == null)
                    {
                        group = new UserCategoryGroup
                        {
                            Id = groupId,
                            UserId = userId,
                            Name = def.Name,
                            ColorValue = def.ColorValue,
                            IconIndex = def.IconIndex,
                            DisplayOrder = def.Order,
                            CreatedAt = DateTime.UtcNow
                        };
                        await _groupRepo.CreateAsync(group);
                        existingGroups.Add(group);
                    }

                    foreach (var cat in matchingCats)
                    {
                        cat.GroupId = group.Id;
                        cat.UpdatedAt = DateTime.UtcNow;
                        await _categoryRepo.UpdateAsync(cat);
                    }
                }

                if (_preferenceRepo != null)
                {
                    if (preference == null)
                    {
                        await _preferenceRepo.CreateAsync(new UserPreference
                        {
                            UserId = userId,
                            DefaultBudgetGroupsVersion = DefaultGroupsVersion
                        });
                    }
                    else
                    {
                        preference.DefaultBudgetGroupsVersion = DefaultGroupsVersion;
                        preference.UpdatedAt = DateTime.UtcNow;
                        await _preferenceRepo.UpdateAsync(preference);
                    }
                }
                _logger.LogInformation("Organized default category groups for user {UserId}", userId);
            }
            finally
            {
                seedLock.Release();
            }
        }

    }
}
