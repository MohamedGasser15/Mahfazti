namespace Mahfazti.Core.Interfaces;

public sealed record AiGatewayResult(string Text, string ModelId, int InputTokens, int OutputTokens, long UsageId);

public interface IAiGateway
{
    Task<AiGatewayResult?> GenerateAsync(string userId, string feature, string prompt,
        bool requireJson, CancellationToken cancellationToken = default,
        Func<string, bool>? validator = null, string? clientRequestId = null);
    Task<long> RecordLocalAsync(string userId, string feature, string source,
        int? proposedCategoryId, int? suggestedAccountId, CancellationToken cancellationToken = default,
        string? clientRequestId = null);
    Task SetProposalAsync(string userId, long usageId, int? categoryId, int? suggestedAccountId,
        CancellationToken cancellationToken = default);
    Task ConfirmAsync(string userId, long usageId, int transactionId, int? categoryId, int? accountId,
        CancellationToken cancellationToken = default);
    Task ReconcileConfirmedAsync(string userId, int transactionId, int? categoryId, int? accountId,
        bool deleted = false, CancellationToken cancellationToken = default);
}
