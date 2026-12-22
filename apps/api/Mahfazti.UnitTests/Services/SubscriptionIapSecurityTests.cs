using Mahfazti.Core.DTOs.Subscription;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;

namespace Mahfazti.UnitTests.Services;

public sealed class SubscriptionIapSecurityTests
{
    [Fact]
    public async Task ClientSuppliedPurchaseIdentifiersCannotActivateProWithoutStoreVerification()
    {
        var subscriptions = new Mock<IRepository<UserSubscription>>();
        var service = new SubscriptionService(
            Mock.Of<IRepository<PricingPlan>>(), subscriptions.Object,
            Mock.Of<IRepository<PaymentLog>>(), Mock.Of<IRepository<PromoCode>>(),
            NullLogger<SubscriptionService>.Instance);

        var result = await service.VerifyIapSubscriptionAsync(42, new VerifyIapSubscriptionDto
        {
            Platform = "ios", ProductId = "pro-yearly", TransactionId = "client-value",
            PurchaseToken = "client-value"
        });

        Assert.False(result.Success);
        Assert.Null(result.Data);
        subscriptions.VerifyNoOtherCalls();
    }
}
