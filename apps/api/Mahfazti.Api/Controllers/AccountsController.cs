using System;
using System.Security.Claims;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Api.Controllers
{
    [Authorize]
    [ApiController]
    [Route("api/[controller]")]
    public class AccountsController : ControllerBase
    {
        private readonly IAccountService _accountService;

        public AccountsController(IAccountService accountService)
        {
            _accountService = accountService;
        }

        private string GetUserId()
        {
            return User.FindFirstValue(ClaimTypes.NameIdentifier)
                ?? throw new UnauthorizedAccessException("User ID not found");
        }

        [HttpGet]
        public async Task<IActionResult> GetAccounts([FromQuery] bool includeArchived = false)
        {
            var userId = GetUserId();
            var accounts = await _accountService.GetAccountsAsync(userId, includeArchived);
            return Ok(accounts);
        }

        [HttpGet("{id:int}")]
        public async Task<IActionResult> GetAccountById(int id)
        {
            var userId = GetUserId();
            var account = await _accountService.GetAccountByIdAsync(id, userId);
            if (account == null) return NotFound(new { message = "Account not found" });
            return Ok(account);
        }

        [HttpPost]
        public async Task<IActionResult> CreateAccount([FromBody] CreateAccountDto dto)
        {
            if (!ModelState.IsValid) return BadRequest(ModelState);

            var userId = GetUserId();
            try
            {
                var result = await _accountService.CreateAccountAsync(userId, dto);
                return CreatedAtAction(nameof(GetAccountById), new { id = result.Id }, result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpPut("{id:int}")]
        public async Task<IActionResult> UpdateAccount(int id, [FromBody] UpdateAccountDto dto)
        {
            if (!ModelState.IsValid) return BadRequest(ModelState);

            var userId = GetUserId();
            try
            {
                var result = await _accountService.UpdateAccountAsync(id, userId, dto);
                if (result == null) return NotFound(new { message = "Account not found" });
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpDelete("{id:int}")]
        public async Task<IActionResult> DeleteAccount(int id)
        {
            var userId = GetUserId();
            try
            {
                var success = await _accountService.DeleteAccountAsync(id, userId);
                if (!success) return NotFound(new { message = "Account not found" });
                return Ok(new { message = "Account deleted successfully" });
            }
            catch (InvalidOperationException ex)
            {
                return Conflict(new { message = ex.Message });
            }
        }

        [HttpGet("wealth-summary")]
        public async Task<IActionResult> GetWealthSummary()
        {
            var userId = GetUserId();
            var summary = await _accountService.GetTotalWealthSummaryAsync(userId);
            return Ok(summary);
        }

        [HttpGet("wealth-history")]
        public async Task<IActionResult> GetWealthHistory([FromQuery] string range = "1M")
        {
            try
            {
                var userId = GetUserId();
                var history = await _accountService.GetWealthHistoryAsync(userId, range);
                return Ok(history);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpGet("{id:int}/metals")]
        public async Task<IActionResult> GetMetalAccountDetails(int id)
        {
            var userId = GetUserId();
            var details = await _accountService.GetMetalAccountDetailsAsync(id, userId);
            if (details == null) return NotFound(new { message = "Metal account not found" });
            return Ok(details);
        }

        [HttpGet("{id:int}/metals/history")]
        public async Task<IActionResult> GetMetalValuationHistory(int id, [FromQuery] string range = "1M")
        {
            try
            {
                var history = await _accountService.GetMetalValuationHistoryAsync(id, GetUserId(), range);
                if (history == null) return NotFound(new { message = "Metal account not found" });
                return Ok(history);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpGet("metals/historical-price")]
        public async Task<IActionResult> GetHistoricalMetalPrice([FromQuery] string metalType,
            [FromQuery] string karat, [FromQuery] string currency, [FromQuery] DateTime date)
        {
            if (metalType is not ("gold" or "silver") || string.IsNullOrWhiteSpace(karat) ||
                string.IsNullOrWhiteSpace(currency) || date == default || date.Date >= DateTime.UtcNow.Date)
                return BadRequest();
            var price = await _accountService.GetHistoricalMetalPricePerGramAsync(metalType, karat, currency, date);
            return price.HasValue ? Ok(new { pricePerGram = price.Value, currency, date }) : NoContent();
        }

        [HttpPost("{id:int}/metals/transactions")]
        public async Task<IActionResult> AddMetalTransaction(int id, [FromBody] CreateMetalTransactionDto dto)
        {
            if (!ModelState.IsValid) return BadRequest(ModelState);
            var userId = GetUserId();
            try
            {
                var result = await _accountService.AddMetalTransactionAsync(id, userId, dto);
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpDelete("{id:int}/metals/transactions/{transactionId:int}")]
        public async Task<IActionResult> DeleteMetalTransaction(int id, int transactionId)
        {
            var userId = GetUserId();
            var success = await _accountService.DeleteMetalTransactionAsync(id, transactionId, userId);
            if (!success) return NotFound(new { message = "Metal transaction not found" });
            return Ok(new { message = "Transaction deleted successfully" });
        }

        [HttpPut("{id:int}/metals/settings")]
        public async Task<IActionResult> UpdateMetalSettings(int id, [FromBody] UpdateMetalSettingsDto dto)
        {
            if (!ModelState.IsValid) return BadRequest(ModelState);
            var userId = GetUserId();
            var result = await _accountService.UpdateMetalSettingsAsync(id, userId, dto);
            if (result == null) return NotFound(new { message = "Metal account not found" });
            return Ok(result);
        }

        [HttpGet("metals/quotes")]
        public async Task<IActionResult> GetMetalQuotes([FromQuery] string currency = "EGP")
        {
            var quotes = await _accountService.GetLiveMetalQuotesAsync(currency);
            return Ok(quotes);
        }

        [HttpGet("exchange-rate")]
        public async Task<IActionResult> GetExchangeRate([FromQuery] string from, [FromQuery] string to)
        {
            if (string.IsNullOrWhiteSpace(from) || string.IsNullOrWhiteSpace(to))
                return BadRequest(new { message = "Both 'from' and 'to' currency codes are required." });

            var rate = await _accountService.GetExchangeRateAsync(from, to);
            return Ok(new
            {
                from = from.Trim().ToUpperInvariant(),
                to = to.Trim().ToUpperInvariant(),
                rate,
                available = rate.HasValue && rate.Value > 0
            });
        }

        [HttpGet("{id:int}/assets")]
        public async Task<IActionResult> GetAssetAccountDetails(int id)
        {
            var userId = GetUserId();
            var details = await _accountService.GetAssetAccountDetailsAsync(id, userId);
            if (details == null) return NotFound(new { message = "Asset account not found" });
            return Ok(details);
        }

        [HttpPost("{id:int}/assets/transactions")]
        public async Task<IActionResult> AddAssetTransaction(int id, [FromBody] CreateAssetTransactionDto dto)
        {
            if (!ModelState.IsValid) return BadRequest(ModelState);
            var userId = GetUserId();
            try
            {
                var result = await _accountService.AddAssetTransactionAsync(id, userId, dto);
                return Ok(result);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (KeyNotFoundException ex)
            {
                return NotFound(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpDelete("{id:int}/assets/transactions/{transactionId:int}")]
        public async Task<IActionResult> DeleteAssetTransaction(int id, int transactionId)
        {
            var userId = GetUserId();
            try
            {
                var success = await _accountService.DeleteAssetTransactionAsync(id, transactionId, userId);
                if (!success) return NotFound(new { message = "Asset transaction not found" });
                return Ok(new { message = "Transaction deleted successfully" });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }

        [HttpPost("{id:int}/assets/delete-with-option")]
        public async Task<IActionResult> DeleteAssetWithOption(int id, [FromBody] DeleteAssetRequestDto dto)
        {
            if (!ModelState.IsValid) return BadRequest(ModelState);
            var userId = GetUserId();
            try
            {
                var success = await _accountService.DeleteAssetWithOptionAsync(id, userId, dto);
                if (!success) return NotFound(new { message = "Asset not found" });
                return Ok(new { message = "Asset deleted successfully" });
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { message = ex.Message });
            }
        }
    }
}
