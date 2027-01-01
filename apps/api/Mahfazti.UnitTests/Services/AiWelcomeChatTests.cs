using System.ComponentModel.DataAnnotations;
using Mahfazti.Core.DTOs.Ai;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;

namespace Mahfazti.UnitTests.Services;

public class AiWelcomeChatTests
{
    private static Repository<T> Repo<T>(ApplicationDbContext db) where T : class =>
        new(db, NullLogger<Repository<T>>.Instance);

    [Fact]
    public async Task Welcome_Is_Persisted_Once_And_Returned_Only_To_Conversation_Owner()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options;
        await using var db = new ApplicationDbContext(options);
        await db.Database.EnsureCreatedAsync();
        using var http = new HttpClient();
        var service = new AiFinancialService(
            http, Repo<AiConversation>(db), Repo<AiMessage>(db), Repo<Account>(db),
            Repo<WalletTransaction>(db), Repo<Category>(db), Repo<UserBudget>(db),
            Mock.Of<IVoiceExpenseService>(), new ConfigurationBuilder().Build(),
            NullLogger<AiFinancialService>.Instance);

        var first = await service.ChatAsync("owner", new AiChatRequestDto
        {
            Message = "Hello", Language = "en", WelcomeMessage = "Welcome from Mahfouz"
        });
        // Consecutive HTTP requests use separate EF tracking scopes.
        db.ChangeTracker.Clear();
        var next = await service.ChatAsync("owner", new AiChatRequestDto
        {
            ConversationId = first.ConversationId, Message = "Continue", Language = "en",
            WelcomeMessage = "This must not be inserted again"
        });
        var history = await service.GetConversationMessagesAsync(first.ConversationId, "owner");
        Assert.Equal(first.ConversationId, next.ConversationId);
        Assert.Equal("assistant", history[0].Role);
        Assert.Equal("Welcome from Mahfouz", history[0].Content);
        Assert.Equal("Hello", history[1].Content);
        Assert.Equal(1, history.Count(m => m.Content == "Welcome from Mahfouz"));
        Assert.DoesNotContain(history, m => m.Content == "This must not be inserted again");
        Assert.Empty(await service.GetConversationMessagesAsync(first.ConversationId, "other-user"));
    }

    [Fact]
    public void Welcome_Message_Has_A_Size_Limit_And_Is_Optional()
    {
        var legacy = new AiChatRequestDto { Message = "Hello" };
        Assert.True(Validator.TryValidateObject(legacy, new ValidationContext(legacy), new List<ValidationResult>(), true));
        var tooLong = new AiChatRequestDto { Message = "Hello", WelcomeMessage = new string('a', 501) };
        Assert.False(Validator.TryValidateObject(tooLong, new ValidationContext(tooLong), new List<ValidationResult>(), true));
    }
}
