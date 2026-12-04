using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Goals;
using Mahfazti.Core.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Mahfazti.Api.Controllers
{
    [Route("api/savings-goals")]
    [ApiController]
    [Authorize]
    public class SavingsGoalsController : ControllerBase
    {
        private readonly ISavingsGoalService _goalService;
        private readonly ICertificateService _certificateService;

        public SavingsGoalsController(
            ISavingsGoalService goalService,
            ICertificateService certificateService)
        {
            _goalService = goalService;
            _certificateService = certificateService;
        }

        private string GetUserId() =>
            User.FindFirstValue(ClaimTypes.NameIdentifier)
            ?? throw new UnauthorizedAccessException("User ID claim not found.");

        [HttpGet]
        public async Task<IActionResult> GetGoals()
        {
            var goals = await _goalService.GetGoalsAsync(GetUserId());
            return Ok(new { success = true, data = goals });
        }

        [HttpGet("{id:int}")]
        public async Task<IActionResult> GetGoal(int id)
        {
            try
            {
                var goal = await _goalService.GetGoalByIdAsync(GetUserId(), id);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
        }

        [HttpPost]
        public async Task<IActionResult> CreateGoal([FromBody] CreateSavingsGoalDto dto)
        {
            try
            {
                var goal = await _goalService.CreateGoalAsync(GetUserId(), dto);
                return Ok(new { success = true, data = goal });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPut("{id:int}")]
        public async Task<IActionResult> UpdateGoal(int id, [FromBody] UpdateSavingsGoalDto dto)
        {
            try
            {
                var goal = await _goalService.UpdateGoalAsync(GetUserId(), id, dto);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{id:int}/contributions")]
        public async Task<IActionResult> AddContribution(int id, [FromBody] AddGoalContributionDto dto)
        {
            try
            {
                var goal = await _goalService.AddContributionAsync(GetUserId(), id, dto);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpGet("{id:int}/transactions")]
        public async Task<IActionResult> GetGoalTransactions(int id)
        {
            try
            {
                var txs = await _goalService.GetGoalTransactionsAsync(GetUserId(), id);
                return Ok(new { success = true, data = txs });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{id:int}/top-up")]
        public async Task<IActionResult> TopUpGoal(int id, [FromBody] TopUpGoalDto dto)
        {
            try
            {
                var goal = await _goalService.TopUpGoalAsync(GetUserId(), id, dto);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{id:int}/withdraw")]
        public async Task<IActionResult> WithdrawFromGoal(int id, [FromBody] WithdrawGoalDto dto)
        {
            try
            {
                var goal = await _goalService.WithdrawFromGoalAsync(GetUserId(), id, dto);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{id:int}/spend")]
        public async Task<IActionResult> SpendFromGoal(int id, [FromBody] SpendGoalDto dto)
        {
            try
            {
                var goal = await _goalService.SpendFromGoalAsync(GetUserId(), id, dto);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpDelete("{id:int}/transactions/{transactionId:int}")]
        public async Task<IActionResult> ReverseGoalTransaction(int id, int transactionId)
        {
            try
            {
                var goal = await _goalService.ReverseGoalTransactionAsync(GetUserId(), id, transactionId);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpDelete("{id:int}")]
        public async Task<IActionResult> DeleteGoal(
            int id,
            [FromQuery] int? destinationAccountId = null,
            [FromQuery] decimal? exchangeRate = null)
        {
            try
            {
                var deleted = await _goalService.DeleteGoalAsync(GetUserId(), id, destinationAccountId, exchangeRate);
                if (!deleted) return NotFound(new { success = false, message = "Savings goal was not found." });
                return Ok(new { success = true });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{id:int}/link-certificate/{certificateId:int}")]
        public async Task<IActionResult> LinkCertificate(int id, int certificateId)
        {
            try
            {
                await _certificateService.LinkCertificateToGoalAsync(GetUserId(), certificateId, id);
                var goal = await _goalService.GetGoalByIdAsync(GetUserId(), id);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpDelete("{id:int}/link-certificate/{certificateId:int}")]
        public async Task<IActionResult> UnlinkCertificate(int id, int certificateId)
        {
            try
            {
                await _certificateService.UnlinkCertificateFromGoalAsync(GetUserId(), certificateId, id);
                var goal = await _goalService.GetGoalByIdAsync(GetUserId(), id);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{id:int}/link-gold/{goldAccountId:int}")]
        public async Task<IActionResult> LinkGold(int id, int goldAccountId)
        {
            try
            {
                var goal = await _goalService.LinkGoldToGoalAsync(GetUserId(), id, goldAccountId);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpDelete("{id:int}/link-gold/{goldAccountId:int}")]
        public async Task<IActionResult> UnlinkGold(int id, int goldAccountId)
        {
            try
            {
                var goal = await _goalService.UnlinkGoldFromGoalAsync(GetUserId(), id, goldAccountId);
                return Ok(new { success = true, data = goal });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (Exception ex) when (ex is ArgumentException or InvalidOperationException)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }
    }
}
