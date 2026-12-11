using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Moq;
using Mahfazti.Api.Controllers;
using Mahfazti.Core.Common;
using Mahfazti.Core.DTOs.Auth;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;

namespace Mahfazti.UnitTests.Security;

public class ExternalLoginRefreshTokenTests
{
    private static Mock<UserManager<ApplicationUser>> CreateUserManagerMock()
    {
        var store = new Mock<IUserStore<ApplicationUser>>();
        return new Mock<UserManager<ApplicationUser>>(
            store.Object, null!, null!, null!, null!, null!, null!, null!, null!);
    }

    private static Mock<SignInManager<ApplicationUser>> CreateSignInManagerMock(
        UserManager<ApplicationUser> userManager)
    {
        var contextAccessor = new Mock<IHttpContextAccessor>();
        var claimsFactory = new Mock<IUserClaimsPrincipalFactory<ApplicationUser>>();
        var options = Options.Create(new IdentityOptions());
        var logger = new Mock<ILogger<SignInManager<ApplicationUser>>>();
        var schemes = new Mock<IAuthenticationSchemeProvider>();
        var confirmation = new Mock<IUserConfirmation<ApplicationUser>>();
        return new Mock<SignInManager<ApplicationUser>>(
            userManager,
            contextAccessor.Object,
            claimsFactory.Object,
            options,
            logger.Object,
            schemes.Object,
            confirmation.Object);
    }

    [Fact]
    public async Task HandleExternalLoginCallbackAsync_ExistingUser_IssuesAndPersistsRefreshToken()
    {
        var user = new ApplicationUser { Id = 42, Email = "oauth@test.com", UserName = "oauth@test.com", Currency = "EGP" };
        var userManager = CreateUserManagerMock();
        var signInManager = CreateSignInManagerMock(userManager.Object);
        var tokenService = new Mock<ITokenService>();
        var accountService = new Mock<IAccountService>();
        var refreshRepo = new Mock<IRefreshTokenRepository>();
        var config = new ConfigurationBuilder().Build();
        var logger = new Mock<ILogger<ExternalLoginService>>();

        var principal = new ClaimsPrincipal(new ClaimsIdentity(new[]
        {
            new Claim(ClaimTypes.Email, "oauth@test.com"),
            new Claim(ClaimTypes.Name, "OAuth User")
        }, "Google"));
        var info = new ExternalLoginInfo(principal, "Google", "google-key-1", "Google");

        signInManager.Setup(x => x.GetExternalLoginInfoAsync(null)).ReturnsAsync(info);
        signInManager.Setup(x => x.ExternalLoginSignInAsync("Google", "google-key-1", false))
            .ReturnsAsync(Microsoft.AspNetCore.Identity.SignInResult.Success);
        signInManager.Setup(x => x.UpdateExternalAuthenticationTokensAsync(info)).ReturnsAsync(IdentityResult.Success);
        userManager.Setup(x => x.FindByLoginAsync("Google", "google-key-1")).ReturnsAsync(user);
        userManager.Setup(x => x.HasPasswordAsync(user)).ReturnsAsync(false);
        tokenService.Setup(x => x.GenerateAccessToken(user)).ReturnsAsync("jwt-access-1");
        tokenService.Setup(x => x.GenerateRefreshToken()).Returns("refresh-token-1");

        var sut = new ExternalLoginService(
            userManager.Object, signInManager.Object, logger.Object,
            tokenService.Object, config, accountService.Object, refreshRepo.Object);

        var result = await sut.HandleExternalLoginCallbackAsync(null!, "mahfazti://callback");

        Assert.Equal("jwt-access-1", result.Token);
        Assert.Equal("refresh-token-1", result.RefreshToken);
        Assert.NotNull(result.RefreshTokenExpiry);
        refreshRepo.Verify(
            r => r.SaveRefreshTokenAsync("42", "refresh-token-1", It.IsAny<DateTime>()),
            Times.Once);
    }

    [Fact]
    public async Task ConfirmExternalUserAsync_NewExternalUser_IssuesAndPersistsRefreshToken()
    {
        var userManager = CreateUserManagerMock();
        var signInManager = CreateSignInManagerMock(userManager.Object);
        var tokenService = new Mock<ITokenService>();
        var accountService = new Mock<IAccountService>();
        var refreshRepo = new Mock<IRefreshTokenRepository>();
        var config = new ConfigurationBuilder().Build();
        var logger = new Mock<ILogger<ExternalLoginService>>();

        var principal = new ClaimsPrincipal(new ClaimsIdentity(new[]
        {
            new Claim(ClaimTypes.Email, "fb@test.com"),
            new Claim(ClaimTypes.Name, "FB User")
        }, "Facebook"));
        var info = new ExternalLoginInfo(principal, "Facebook", "fb-key-1", "Facebook");

        signInManager.Setup(x => x.GetExternalLoginInfoAsync(null)).ReturnsAsync(info);
        userManager.Setup(x => x.CreateAsync(It.IsAny<ApplicationUser>()))
            .Callback<ApplicationUser>(u => u.Id = 77)
            .ReturnsAsync(IdentityResult.Success);
        userManager.Setup(x => x.AddToRoleAsync(It.IsAny<ApplicationUser>(), It.IsAny<string>()))
            .ReturnsAsync(IdentityResult.Success);
        userManager.Setup(x => x.AddLoginAsync(It.IsAny<ApplicationUser>(), info))
            .ReturnsAsync(IdentityResult.Success);
        userManager.Setup(x => x.UpdateAsync(It.IsAny<ApplicationUser>()))
            .ReturnsAsync(IdentityResult.Success);
        accountService.Setup(x => x.EnsureDefaultAccountAsync(
                It.IsAny<string>(), It.IsAny<string>(), It.IsAny<string?>()))
            .ReturnsAsync(new Mahfazti.Core.DTOs.Accounts.AccountDto());
        tokenService.Setup(x => x.GenerateAccessToken(It.IsAny<ApplicationUser>())).ReturnsAsync("jwt-fb-1");
        tokenService.Setup(x => x.GenerateRefreshToken()).Returns("refresh-fb-1");

        var sut = new ExternalLoginService(
            userManager.Object, signInManager.Object, logger.Object,
            tokenService.Object, config, accountService.Object, refreshRepo.Object);

        var result = await sut.ConfirmExternalUserAsync(new ExternalLoginConfirmationDto
        {
            Email = "fb@test.com",
            Name = "FB User"
        });

        Assert.Equal("jwt-fb-1", result.Token);
        Assert.Equal("refresh-fb-1", result.RefreshToken);
        Assert.NotNull(result.RefreshTokenExpiry);
        refreshRepo.Verify(
            r => r.SaveRefreshTokenAsync("77", "refresh-fb-1", It.IsAny<DateTime>()),
            Times.Once);
    }

    [Theory]
    [InlineData("https://evil.com/steal")]
    [InlineData("//evil.com/steal")]
    [InlineData("/\\evil.com/steal")]
    [InlineData("%2F%2Fevil.com/steal")]
    [InlineData("javascript:alert(1)")]
    [InlineData("/relative/path")]
    [InlineData("")]
    [InlineData(null)]
    public void IsAllowedExternalReturnUrl_RejectsUntrustedOrAmbiguousUrls(string? candidate)
    {
        Assert.False(AuthController.IsAllowedExternalReturnUrl(candidate));
    }

    [Fact]
    public void IsAllowedExternalReturnUrl_AllowsExplicitMahfaztiScheme()
    {
        Assert.True(AuthController.IsAllowedExternalReturnUrl("mahfazti://auth/callback"));
    }

    [Theory]
    [InlineData("https://evil.com", null)]
    [InlineData("//evil.com", "access_denied")]
    [InlineData("%2F%2Fevil.com", "server_error")]
    [InlineData("mahfazti://auth", null)]
    public async Task AuthController_LegacyExternalEndpoints_AreDisabledAndNeverRedirectOrLeakTokens(
        string returnUrl, string? remoteError)
    {
        var authService = new Mock<IAuthService>();
        var userService = new Mock<IUserService>();
        var extService = new Mock<IExternalLoginService>(MockBehavior.Strict);
        var env = new Mock<IWebHostEnvironment>();
        var logger = new Mock<ILogger<AuthController>>();
        var config = new ConfigurationBuilder().Build();

        var sut = new AuthController(
            authService.Object, userService.Object, extService.Object, config, env.Object, logger.Object);
        sut.ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() };

        var initRes = Assert.IsType<ObjectResult>(sut.ExternalLogin("Google", returnUrl));
        Assert.Equal(StatusCodes.Status410Gone, initRes.StatusCode);

        var cbRes = Assert.IsType<ObjectResult>(await sut.ExternalLoginCallback(returnUrl, remoteError));
        Assert.Equal(StatusCodes.Status410Gone, cbRes.StatusCode);
        var serializedCb = System.Text.Json.JsonSerializer.Serialize(cbRes.Value);
        Assert.DoesNotContain(returnUrl, serializedCb, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("refreshToken", serializedCb, StringComparison.OrdinalIgnoreCase);

        var confirmRes = Assert.IsType<ObjectResult>(await sut.ExternalLoginConfirmation(new ExternalLoginConfirmationDto()));
        Assert.Equal(StatusCodes.Status410Gone, confirmRes.StatusCode);
    }

    [Fact]
    public async Task AuthController_GoogleMobile_And_FacebookMobile_IssueRefreshTokenInBodyOnly()
    {
        var authService = new Mock<IAuthService>();
        var userService = new Mock<IUserService>();
        var extService = new Mock<IExternalLoginService>();
        var env = new Mock<IWebHostEnvironment>();
        var logger = new Mock<ILogger<AuthController>>();
        var config = new ConfigurationBuilder().Build();

        extService.Setup(x => x.HandleGoogleMobileLoginAsync("google-id-token"))
            .ReturnsAsync(new ExternalLoginCallbackResultDTO
            {
                Email = "g@test.com",
                Currency = "EGP",
                Token = "jwt-g",
                RefreshToken = "rt-g",
                RefreshTokenExpiry = DateTime.UtcNow.AddDays(7),
                Message = "OK"
            });

        extService.Setup(x => x.HandleFacebookMobileLoginAsync("fb-access-token"))
            .ReturnsAsync(new ExternalLoginCallbackResultDTO
            {
                Email = "f@test.com",
                Currency = "EGP",
                Token = "jwt-f",
                RefreshToken = "rt-f",
                RefreshTokenExpiry = DateTime.UtcNow.AddDays(7),
                Message = "OK"
            });

        var sut = new AuthController(
            authService.Object, userService.Object, extService.Object, config, env.Object, logger.Object);
        sut.ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() };

        var gRes = Assert.IsType<OkObjectResult>(await sut.GoogleMobileLogin(new GoogleMobileLoginDto { IdToken = "google-id-token" }));
        var gJson = System.Text.Json.JsonSerializer.Serialize(gRes.Value);
        Assert.Contains("rt-g", gJson);
        Assert.Contains("jwt-g", gJson);

        var fRes = Assert.IsType<OkObjectResult>(await sut.FacebookMobileLogin(new FacebookMobileLoginDto { AccessToken = "fb-access-token" }));
        var fJson = System.Text.Json.JsonSerializer.Serialize(fRes.Value);
        Assert.Contains("rt-f", fJson);
        Assert.Contains("jwt-f", fJson);
    }
}
