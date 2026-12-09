using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs;
using Mahfazti.Core.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Mahfazti.Api.Controllers
{
    [Route("api/recurring-incomes")]
    [ApiController]
    [Authorize]
    public class RecurringIncomeController : ControllerBase
    {
        private readonly IRecurringIncomeService _recurringIncomeService;

        public RecurringIncomeController(IRecurringIncomeService recurringIncomeService)
        {
            _recurringIncomeService = recurringIncomeService;
        }

        private string GetUserId() =>
            User.FindFirstValue(ClaimTypes.NameIdentifier)
            ?? User.FindFirstValue("sub")
            ?? throw new UnauthorizedAccessException("User ID not found in token.");

        [HttpGet]
        public async Task<IActionResult> GetOverview(
            [FromQuery] int? accountId = null,
            [FromQuery] int? month = null,
            [FromQuery] int? year = null)
        {
            var overview = await _recurringIncomeService.GetOverviewAsync(GetUserId(), accountId, month, year);
            return Ok(overview);
        }

        [HttpPost]
        public async Task<IActionResult> CreateSource([FromBody] CreateRecurringIncomeDto dto)
        {
            try
            {
                var created = await _recurringIncomeService.CreateSourceAsync(GetUserId(), dto);
                return Ok(created);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpPut("{id:int}")]
        public async Task<IActionResult> UpdateSource(int id, [FromBody] UpdateRecurringIncomeDto dto)
        {
            try
            {
                var updated = await _recurringIncomeService.UpdateSourceAsync(GetUserId(), id, dto);
                return Ok(updated);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpPut("{id:int}/status")]
        [HttpPatch("{id:int}/status")]
        public async Task<IActionResult> ToggleStatus(int id, [FromBody] ToggleRecurringIncomeStatusDto dto)
        {
            try
            {
                var updated = await _recurringIncomeService.ToggleStatusAsync(GetUserId(), id, dto.IsActive);
                return Ok(updated);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpDelete("{id:int}")]
        public async Task<IActionResult> DeleteSource(int id, [FromQuery] bool deletePastTransactions = false)
        {
            try
            {
                await _recurringIncomeService.DeleteSourceAsync(GetUserId(), id, deletePastTransactions);
                return Ok(new { message = "Recurring income source deleted." });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
        }

        [HttpPost("{id:int}/record-payment")]
        public async Task<IActionResult> RecordPayment(int id, [FromBody] RecordRecurringIncomePaymentDto dto)
        {
            try
            {
                var payout = await _recurringIncomeService.RecordPaymentAsync(GetUserId(), id, dto);
                return Ok(payout);
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }
    }
}
