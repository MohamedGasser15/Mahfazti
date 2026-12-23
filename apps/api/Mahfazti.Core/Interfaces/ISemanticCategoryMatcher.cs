using Mahfazti.Core.Entities;

namespace Mahfazti.Core.Interfaces
{
    public sealed record SemanticCategoryMatch(int CategoryId, double Similarity);

    public interface ISemanticCategoryMatcher
    {
        Task<SemanticCategoryMatch?> MatchAsync(
            string text,
            IReadOnlyCollection<Category> categories,
            CancellationToken cancellationToken = default);
    }
}
