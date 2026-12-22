using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Core.Services;

public sealed record VoiceHistoryMatch(int? CategoryId, int? SuggestedAccountId, double Confidence, int EvidenceCount);

/// <summary>Reads a bounded, user-scoped slice of confirmed ledger entries. No user text is persisted.</summary>
public sealed class VoiceHistoryMatcher
{
    private readonly IRepository<WalletTransaction> _transactions;

    public VoiceHistoryMatcher(IRepository<WalletTransaction> transactions) => _transactions = transactions;

    public async Task<VoiceHistoryMatch> MatchAsync(
        string userId, string text, string type,
        IReadOnlyCollection<Category> categories, IReadOnlyCollection<Account> accounts,
        CancellationToken cancellationToken = default)
    {
        var words = Keywords(text);
        if (words.Count == 0) return new(null, null, 0, 0);

        // The composite UserId/Type/CreatedAt index bounds this query even for large ledgers.
        var recent = await _transactions.GetAllAsync(
            t => t.UserId == userId && !t.IsDeleted && t.Type == type &&
                 t.CreatedAt >= DateTime.UtcNow.AddYears(-2),
            orderBy: q => q.OrderByDescending(t => t.CreatedAt).ThenByDescending(t => t.Id),
            take: 400, cancellationToken: cancellationToken);

        var candidates = recent
            .Where(t => t.Amount > 0 && t.Type != "Transfer" &&
                        !(t.Tags ?? "").Contains("opening_balance", StringComparison.OrdinalIgnoreCase) &&
                        !(t.Tags ?? "").Contains("balance_adjustment", StringComparison.OrdinalIgnoreCase))
            .Select(t => new { Transaction = t, Score = Similarity(words,
                Keywords(string.IsNullOrWhiteSpace(t.Description) ? t.Title : t.Description)) })
            .Where(x => x.Score >= 0.65)
            .OrderByDescending(x => x.Score).Take(12).ToList();

        if (candidates.Count == 0) return new(null, null, 0, 0);
        var best = candidates[0];
        var conflicting = candidates.Any(x => x.Score >= best.Score - 0.08 &&
            x.Transaction.CategoryId != best.Transaction.CategoryId);
        var category = categories.FirstOrDefault(c => c.Id == best.Transaction.CategoryId &&
            c.IsActive && (c.UserId == null || c.UserId == userId));
        var account = accounts.FirstOrDefault(a => a.Id == best.Transaction.AccountId &&
            a.UserId == userId && !a.IsDeleted);
        // A single generic word is never enough for automatic category selection.
        var reliable = !conflicting && category != null &&
            (best.Score >= 0.90 || (best.Score >= 0.75 && candidates.Count(x =>
                x.Transaction.CategoryId == best.Transaction.CategoryId) >= 2));
        return new(reliable ? category!.Id : null, account?.Id,
            reliable ? Math.Min(0.95, best.Score) : Math.Min(0.70, best.Score), candidates.Count);
    }

    internal static HashSet<string> Keywords(string value)
    {
        var normalized = value.ToLowerInvariant().Normalize(NormalizationForm.FormD);
        normalized = new string(normalized.Where(c => CharUnicodeInfo.GetUnicodeCategory(c) !=
            UnicodeCategory.NonSpacingMark).ToArray());
        normalized = normalized.Replace('أ', 'ا').Replace('إ', 'ا').Replace('آ', 'ا')
            .Replace('ى', 'ي').Replace('ة', 'ه');
        normalized = Regex.Replace(normalized, "[٠-٩۰-۹0-9]+([.,][٠-٩۰-۹0-9]+)?", " ");
        var stop = new HashSet<string>(StringComparer.Ordinal)
        {
            "اشتريت", "اشتري", "جبت", "دفعت", "صرف", "صرفت", "من", "في", "على", "علي", "ب", "جنيه", "جنيهات", "امبارح",
            "اليوم", "النهارده", "انا", "قهوه", "coffee", "bought", "paid", "spent", "from", "at", "the", "egp", "usd"
        };
        return Regex.Matches(normalized, @"[\p{L}]{3,}").Select(m => m.Value)
            .Where(w => !stop.Contains(w)).ToHashSet(StringComparer.Ordinal);
    }

    internal static double Similarity(HashSet<string> query, HashSet<string> previous)
    {
        if (query.Count == 0 || previous.Count == 0) return 0;
        var shared = query.Intersect(previous).Count();
        if (shared == 0) return 0;
        return (double)shared / Math.Max(query.Count, previous.Count);
    }
}
