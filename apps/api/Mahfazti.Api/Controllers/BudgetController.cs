using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Mahfazti.Core.DTOs.Budget;
using Mahfazti.Core.DTOs.Category;
using Mahfazti.Core.DTOs.CategoryGroups;
using Mahfazti.Core.Interfaces;
using Mahfazti.Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;

namespace Mahfazti.Api.Controllers
{
    [ApiController]
    [Authorize]
    [Route("api/[controller]")]
    public class BudgetController : ControllerBase
    {
        private readonly IBudgetService _budgetService;
        private readonly ICategoryService _categoryService;
        private readonly ICategoryGroupService _categoryGroupService;
        private readonly ApplicationDbContext _db;

        public BudgetController(
            IBudgetService budgetService,
            ICategoryService categoryService,
            ICategoryGroupService categoryGroupService,
            ApplicationDbContext db)
        {
            _budgetService = budgetService;
            _categoryService = categoryService;
            _categoryGroupService = categoryGroupService;
            _db = db;
        }

        private string GetUserId()
        {
            return User.FindFirstValue(ClaimTypes.NameIdentifier)
                ?? throw new UnauthorizedAccessException("User ID not found");
        }

        [HttpGet]
        public async Task<IActionResult> GetBudget(
            [FromQuery] int? month = null,
            [FromQuery] int? year = null,
            [FromQuery] int? tzOffsetMinutes = null)
        {
            var userId = GetUserId();
            var result = await _budgetService.GetBudgetAsync(userId, month, year, tzOffsetMinutes);
            return Ok(result);
        }

        [HttpPut]
        public async Task<IActionResult> UpdateMonthlyBudget([FromBody] UpdateMonthlyBudgetDto dto)
        {
            if (dto.MonthlyBudget < 0)
            {
                return BadRequest(new { message = "Budget amount cannot be negative." });
            }

            var userId = GetUserId();
            await _budgetService.UpdateMonthlyBudgetAsync(
                userId,
                dto.MonthlyBudget,
                dto.Month,
                dto.Year,
                dto.Scope,
                dto.TzOffsetMinutes);
            return NoContent();
        }

        [HttpPut("category")]
        public async Task<IActionResult> UpdateCategoryBudget([FromBody] UpdateCategoryBudgetDto dto)
        {
            if (dto.Budget < 0)
            {
                return BadRequest(new { message = "Category budget cannot be negative." });
            }

            try
            {
                var userId = GetUserId();
                await _budgetService.UpdateCategoryBudgetAsync(
                    userId,
                    dto.CategoryId,
                    dto.Budget,
                    dto.Month,
                    dto.Year,
                    dto.Scope,
                    dto.TzOffsetMinutes);
                return NoContent();
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpPut("group")]
        public async Task<IActionResult> UpdateGroupBudget([FromBody] UpdateGroupBudgetDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.GroupId))
            {
                return BadRequest(new { message = "Group ID is required." });
            }
            if (dto.Budget < 0)
            {
                return BadRequest(new { message = "Group budget cannot be negative." });
            }

            try
            {
                var userId = GetUserId();
                await _budgetService.UpdateGroupBudgetAsync(
                    userId,
                    dto.GroupId,
                    dto.Budget,
                    dto.Month,
                    dto.Year,
                    dto.Scope,
                    dto.TzOffsetMinutes);
                return NoContent();
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpPost("category-mutation")]
        public async Task<IActionResult> ApplyCategoryMutation([FromBody] ApplyBudgetCategoryMutationDto dto)
        {
            if (dto.CategoryBudget < 0 || dto.GroupBudget < 0)
                return BadRequest(new { message = "Budget amounts cannot be negative." });
            if (dto.GroupBudget.HasValue && string.IsNullOrWhiteSpace(dto.GroupBudgetGroupId))
                return BadRequest(new { message = "Group budget requires a group ID." });
            if (dto.GroupBudget.HasValue && dto.ChangeGroup && dto.GroupId != dto.GroupBudgetGroupId)
                return BadRequest(new { message = "Group budget must belong to the selected group." });
            if (dto.CategoryId == null && (string.IsNullOrWhiteSpace(dto.NameAr) || string.IsNullOrWhiteSpace(dto.NameEn)))
                return BadRequest(new { message = "Category name is required." });

            var userId = GetUserId();
            await using var transaction = await _db.Database.BeginTransactionAsync();
            try
            {
                int categoryId;
                if (dto.CategoryId.HasValue)
                {
                    categoryId = dto.CategoryId.Value;
                    var category = await _db.Categories.AsNoTracking()
                        .FirstOrDefaultAsync(c => c.Id == categoryId && c.IsActive && (c.UserId == userId || c.UserId == null));
                    if (category == null) throw new KeyNotFoundException("Category not found.");
                    if ((dto.ChangeGroup || dto.NameAr != null || dto.NameEn != null) && category.UserId != userId)
                        return BadRequest(new { message = "Shared categories cannot be edited." });

                    if (dto.NameAr != null || dto.NameEn != null)
                    {
                        if (string.IsNullOrWhiteSpace(dto.NameAr) || string.IsNullOrWhiteSpace(dto.NameEn))
                            return BadRequest(new { message = "Both category names are required." });
                        var updated = await _categoryService.UpdateCategoryAsync(new UpdateCategoryDto
                        {
                            Id = categoryId,
                            NameAr = dto.NameAr.Trim(),
                            NameEn = dto.NameEn.Trim(),
                            Type = category.Type
                        }, userId);
                        if (updated == null) throw new KeyNotFoundException("Category not found.");
                    }
                }
                else
                {
                    var created = await _categoryService.CreateCategoryAsync(new CreateCategoryDto
                    {
                        NameAr = dto.NameAr!.Trim(),
                        NameEn = dto.NameEn!.Trim(),
                        Type = "Expense"
                    }, userId);
                    categoryId = created.Id;
                }

                if (dto.ChangeGroup)
                {
                    var assigned = await _categoryGroupService.AssignCategoryToGroupAsync(userId,
                        new AssignCategoryGroupDto { CategoryId = categoryId, GroupId = dto.GroupId });
                    if (!assigned) throw new KeyNotFoundException("Category group not found.");
                }

                if (dto.CategoryBudget.HasValue)
                    await _budgetService.UpdateCategoryBudgetAsync(userId, categoryId, dto.CategoryBudget.Value,
                        dto.Month, dto.Year, dto.Scope, dto.TzOffsetMinutes);
                if (dto.GroupBudget.HasValue)
                    await _budgetService.UpdateGroupBudgetAsync(userId, dto.GroupBudgetGroupId!, dto.GroupBudget.Value,
                        dto.Month, dto.Year, dto.Scope, dto.TzOffsetMinutes);

                await transaction.CommitAsync();
                return Ok(new { categoryId });
            }
            catch (KeyNotFoundException ex)
            {
                await transaction.RollbackAsync();
                return NotFound(new { message = ex.Message });
            }
            catch (ArgumentException ex)
            {
                await transaction.RollbackAsync();
                return BadRequest(new { message = ex.Message });
            }
            catch
            {
                await transaction.RollbackAsync();
                throw;
            }
        }

        [HttpGet("billing-cycle/preview")]
        public async Task<IActionResult> GetBillingCyclePreview(
            [FromQuery] int startDay = 1,
            [FromQuery] int? tzOffsetMinutes = null)
        {
            if (startDay < 1 || startDay > 31)
            {
                return BadRequest(new { message = "Start day must be between 1 and 31." });
            }

            var userId = GetUserId();
            var preview = await _budgetService.GetBillingCyclePreviewAsync(
                userId,
                startDay,
                tzOffsetMinutes);
            return Ok(preview);
        }

        [HttpPut("billing-cycle")]
        public async Task<IActionResult> UpdateBillingCycle([FromBody] UpdateBillingCycleDto dto)
        {
            if (dto.StartDay < 1 || dto.StartDay > 31)
            {
                return BadRequest(new { message = "Start day must be between 1 and 31." });
            }

            var userId = GetUserId();
            var result = await _budgetService.UpdateBillingCycleAsync(
                userId,
                dto.StartDay,
                dto.StartNow,
                dto.TzOffsetMinutes);
            return Ok(result);
        }
    }
}
