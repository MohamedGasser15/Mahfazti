using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.CreditCards;
using Mahfazti.Core.Interfaces;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Mahfazti.Api.Controllers
{
    [ApiController]
    [Route("api/credit-cards")]
    [Authorize]
    public class CreditCardsController : ControllerBase
    {
        private readonly ICreditCardService _creditCardService;

        public CreditCardsController(ICreditCardService creditCardService)
        {
            _creditCardService = creditCardService;
        }

        private string GetUserId() =>
            User.FindFirstValue(ClaimTypes.NameIdentifier) ?? string.Empty;

        [HttpGet("{accountId:int}/details")]
        public async Task<IActionResult> GetDetails(int accountId)
        {
            try
            {
                var result = await _creditCardService.GetCreditCardDetailsAsync(GetUserId(), accountId);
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

        [HttpPost("{accountId:int}/statements")]
        public async Task<IActionResult> AddStatement(int accountId, [FromBody] AddCreditCardStatementDto dto)
        {
            try
            {
                var result = await _creditCardService.AddStatementBillAsync(GetUserId(), accountId, dto);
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

        [HttpPost("{accountId:int}/installments")]
        public async Task<IActionResult> TrackInstallment(int accountId, [FromBody] TrackInstallmentDto dto)
        {
            try
            {
                var result = await _creditCardService.TrackInstallmentAsync(GetUserId(), accountId, dto);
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

        [HttpPut("{accountId:int}/installments/{planId:int}")]
        public async Task<IActionResult> UpdateInstallment(int accountId, int planId, [FromBody] UpdateInstallmentDto dto)
        {
            try
            {
                var result = await _creditCardService.UpdateInstallmentAsync(GetUserId(), accountId, planId, dto);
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

        [HttpDelete("{accountId:int}/installments/{planId:int}")]
        public async Task<IActionResult> DeleteInstallment(int accountId, int planId)
        {
            try
            {
                var deleted = await _creditCardService.DeleteInstallmentAsync(GetUserId(), accountId, planId);
                if (!deleted) return NotFound(new { success = false, message = "Installment plan not found." });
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

        [HttpPost("{accountId:int}/pay")]
        public async Task<IActionResult> PayCard(int accountId, [FromBody] PayCreditCardDto dto)
        {
            try
            {
                var result = await _creditCardService.PayCardAsync(GetUserId(), accountId, dto);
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

        [HttpPost("{accountId:int}/adjust-available-credit")]
        public async Task<IActionResult> UpdateAvailableCredit(int accountId, [FromBody] UpdateAvailableCreditDto dto)
        {
            try
            {
                var result = await _creditCardService.UpdateAvailableCreditAsync(GetUserId(), accountId, dto);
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

        [HttpPost("{accountId:int}/split-balance")]
        public async Task<IActionResult> SplitBalance(int accountId, [FromBody] SplitExistingCreditBalanceDto dto)
        {
            try
            {
                var result = await _creditCardService.SplitExistingBalanceAsync(GetUserId(), accountId, dto);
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

        [HttpPut("{accountId:int}/default-payment-account")]
        public async Task<IActionResult> SetDefaultPaymentAccount(int accountId, [FromBody] SetDefaultPaymentAccountDto dto)
        {
            try
            {
                var result = await _creditCardService.SetDefaultPaymentAccountAsync(GetUserId(), accountId, dto);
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
            var items = await _creditCardService.GetUpcomingCreditCardItemsAsync(GetUserId());
            return Ok(new { success = true, data = items });
        }
    }
}
