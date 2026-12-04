using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Certificates;
using Mahfazti.Core.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Mahfazti.Api.Controllers
{
    [ApiController]
    [Route("api/certificates")]
    [Authorize]
    public class CertificatesController : ControllerBase
    {
        private readonly ICertificateService _certificateService;

        public CertificatesController(ICertificateService certificateService)
        {
            _certificateService = certificateService;
        }

        private string GetUserId() =>
            User.FindFirstValue(ClaimTypes.NameIdentifier) ?? string.Empty;

        [HttpPost("preview")]
        public async Task<IActionResult> Preview([FromBody] CreateCertificateDto dto)
        {
            try
            {
                var result = await _certificateService.PreviewCertificateAsync(GetUserId(), dto);
                return Ok(new { success = true, data = result });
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

        [HttpPost]
        public async Task<IActionResult> Create([FromBody] CreateCertificateDto dto)
        {
            try
            {
                var result = await _certificateService.CreateCertificateAsync(GetUserId(), dto);
                return Ok(new { success = true, data = result });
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

        [HttpGet("{accountId:int}/details")]
        public async Task<IActionResult> GetDetails(int accountId)
        {
            try
            {
                var result = await _certificateService.GetCertificateDetailsAsync(GetUserId(), accountId);
                return Ok(new { success = true, data = result });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPut("{accountId:int}")]
        public async Task<IActionResult> Update(int accountId, [FromBody] UpdateCertificateDto dto)
        {
            try
            {
                var result = await _certificateService.UpdateCertificateAsync(GetUserId(), accountId, dto);
                return Ok(new { success = true, data = result });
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

        [HttpPost("{accountId:int}/payouts")]
        public async Task<IActionResult> RecordIncome(int accountId, [FromBody] RecordCertificateIncomeDto dto)
        {
            try
            {
                var result = await _certificateService.RecordIncomeAsync(GetUserId(), accountId, dto);
                return Ok(new { success = true, data = result });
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

        [HttpPut("{accountId:int}/payouts/{payoutId:int}")]
        public async Task<IActionResult> UpdateIncome(int accountId, int payoutId, [FromBody] UpdateCertificateIncomeDto dto)
        {
            try
            {
                var result = await _certificateService.UpdateIncomeAsync(GetUserId(), accountId, payoutId, dto);
                return Ok(new { success = true, data = result });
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

        [HttpDelete("{accountId:int}/payouts/{payoutId:int}")]
        public async Task<IActionResult> DeleteIncome(int accountId, int payoutId)
        {
            try
            {
                var deleted = await _certificateService.DeleteIncomeAsync(GetUserId(), accountId, payoutId);
                if (!deleted) return NotFound(new { success = false, message = "Certificate payout record was not found." });
                return Ok(new { success = true });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpDelete("{accountId:int}/subscription")]
        public async Task<IActionResult> DeleteSubscription(int accountId)
        {
            try
            {
                var result = await _certificateService.DeleteSubscriptionAsync(GetUserId(), accountId);
                return Ok(new { success = true, data = result });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{accountId:int}/acknowledge-maturity")]
        public async Task<IActionResult> AcknowledgeMaturity(int accountId)
        {
            try
            {
                var result = await _certificateService.AcknowledgeMaturityAsync(GetUserId(), accountId);
                return Ok(new { success = true, data = result });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { success = false, message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        [HttpPost("{accountId:int}/transfer-to-goal")]
        public async Task<IActionResult> TransferMaturedPrincipalToGoal(int accountId, [FromBody] TransferMaturedPrincipalDto dto)
        {
            try
            {
                var result = await _certificateService.TransferMaturedPrincipalToGoalAsync(GetUserId(), accountId, dto);
                return Ok(new { success = true, data = result });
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

        [HttpPost("{accountId:int}/goal-links")]
        public async Task<IActionResult> LinkToGoal(int accountId, [FromBody] LinkCertificateToGoalDto dto)
        {
            try
            {
                var targetId = dto.SavingsGoalId ?? dto.GoalAccountId;
                var kind = dto.TargetKind ?? (dto.SavingsGoalId.HasValue ? "savings_goal" : null);
                var result = await _certificateService.LinkCertificateToGoalAsync(GetUserId(), accountId, targetId, kind);
                return Ok(new { success = true, data = result });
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

        [HttpDelete("{accountId:int}/goal-links/{goalAccountId:int}")]
        public async Task<IActionResult> UnlinkFromGoal(int accountId, int goalAccountId, [FromQuery] string? targetKind = null)
        {
            try
            {
                var result = await _certificateService.UnlinkCertificateFromGoalAsync(GetUserId(), accountId, goalAccountId, targetKind);
                return Ok(new { success = true, data = result });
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

        [HttpGet("upcoming")]
        public async Task<IActionResult> GetUpcoming()
        {
            var items = await _certificateService.GetUpcomingCertificatePayoutsAsync(GetUserId());
            return Ok(new { success = true, data = items });
        }

        [HttpPost("process-due")]
        public async Task<IActionResult> ProcessDue([FromQuery] DateTime? asOfUtc = null)
        {
            var processed = await _certificateService.ProcessDueAutoPayoutsAsync(asOfUtc);
            return Ok(new { success = true, processed });
        }
    }
}
