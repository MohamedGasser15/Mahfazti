using System;
using System.Collections.Generic;
using System.Security.Claims;
using System.Threading.Tasks;
using Mahfazti.Api.Controllers;
using Mahfazti.Core.DTOs.CreditCards;
using Mahfazti.Core.Interfaces;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Controllers
{
    public class CreditCardsControllerTests
    {
        private readonly Mock<ICreditCardService> _serviceMock = new();
        private readonly CreditCardsController _controller;

        public CreditCardsControllerTests()
        {
            _controller = new CreditCardsController(_serviceMock.Object)
            {
                ControllerContext = new ControllerContext
                {
                    HttpContext = new DefaultHttpContext
                    {
                        User = new ClaimsPrincipal(new ClaimsIdentity(new[]
                        {
                            new Claim(ClaimTypes.NameIdentifier, "user-1")
                        }, "test"))
                    }
                }
            };
        }

        [Fact]
        public async Task GetDetails_ReturnsOk_WhenFound_AndNotFound_WhenMissing()
        {
            _serviceMock.Setup(s => s.GetCreditCardDetailsAsync("user-1", 1))
                .ReturnsAsync(new CreditCardDetailsDto { AccountId = 1, TotalYouOwe = 5000m, AvailableCredit = 45000m });
            _serviceMock.Setup(s => s.GetCreditCardDetailsAsync("user-1", 99))
                .ThrowsAsync(new KeyNotFoundException("Not found"));

            var ok = await _controller.GetDetails(1);
            Assert.IsType<OkObjectResult>(ok);

            var notFound = await _controller.GetDetails(99);
            Assert.IsType<NotFoundObjectResult>(notFound);
        }

        [Fact]
        public async Task PayCard_ReturnsBadRequest_OnOverpayment()
        {
            _serviceMock.Setup(s => s.PayCardAsync("user-1", 1, It.IsAny<PayCreditCardDto>()))
                .ThrowsAsync(new InvalidOperationException("Credit card repayment exceeds current debt."));

            var result = await _controller.PayCard(1, new PayCreditCardDto { FromAccountId = 2, AmountInCardCurrency = 6000m });
            Assert.IsType<BadRequestObjectResult>(result);
        }

        [Fact]
        public async Task GetUpcoming_ReturnsOkWithUpcomingItems()
        {
            _serviceMock.Setup(s => s.GetUpcomingCreditCardItemsAsync("user-1"))
                .ReturnsAsync(new List<CreditCardUpcomingItemDto>
                {
                    new() { Kind = "statement_due", AccountId = 1, Title = "CIB statement bill", Amount = 2000m, DueDate = DateTime.UtcNow.AddDays(10) }
                });

            var result = await _controller.GetUpcoming();
            Assert.IsType<OkObjectResult>(result);
        }
    }
}
