using System.Linq.Expressions;
using Mahfazti.Core.DTOs.Accounts;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Microsoft.Extensions.Logging;
using Moq;

namespace Mahfazti.UnitTests.Services;

public class AccountServiceTests
{
    [Theory]
    [InlineData(null, "vodafone", "vodafone")]
    [InlineData("orange", null, "orange")]
    public async Task UpdateEWallet_ShouldStoreProviderOutsideInstitutionForeignKey(
        string? eWalletProvider,
        string? legacyInstitutionId,
        string expectedProvider)
    {
        var account = new Account
        {
            Id = 7,
            UserId = "user-1",
            Name = "Mobile wallet",
            Type = "ewallet",
            Currency = "EGP",
            IsMain = true
        };
        var accountRepository = new Mock<IRepository<Account>>();
        var institutionRepository = new Mock<IRepository<FinancialInstitution>>();

        accountRepository
            .Setup(repository => repository.GetAsync(
                It.IsAny<Expression<Func<Account, bool>>>(),
                null,
                true,
                default))
            .ReturnsAsync(account);
        accountRepository
            .Setup(repository => repository.GetAllAsync(
                It.IsAny<Expression<Func<Account, bool>>>(),
                null,
                true,
                It.IsAny<Func<IQueryable<Account>, IOrderedQueryable<Account>>>(),
                null,
                default))
            .ReturnsAsync([account]);

        var service = new AccountService(
            accountRepository.Object,
            institutionRepository.Object,
            Mock.Of<ILogger<AccountService>>());

        var result = await service.UpdateAccountAsync(7, "user-1", new UpdateAccountDto
        {
            Name = "Mobile wallet",
            Type = "ewallet",
            Currency = "EGP",
            IsMain = true,
            InstitutionId = legacyInstitutionId,
            EWalletProvider = eWalletProvider
        });

        Assert.NotNull(result);
        Assert.Equal(expectedProvider, result.EWalletProvider);
        Assert.Null(result.InstitutionId);
        Assert.Equal(expectedProvider, account.EWalletProvider);
        Assert.Null(account.InstitutionId);
        institutionRepository.Verify(
            repository => repository.GetAsync(
                It.IsAny<Expression<Func<FinancialInstitution, bool>>>(),
                It.IsAny<string?>(),
                It.IsAny<bool>(),
                It.IsAny<CancellationToken>()),
            Times.Never);
    }
}
