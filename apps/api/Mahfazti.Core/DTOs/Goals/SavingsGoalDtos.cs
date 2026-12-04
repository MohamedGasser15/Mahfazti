using System;
using System.Collections.Generic;
using Mahfazti.Core.DTOs.Accounts;

namespace Mahfazti.Core.DTOs.Goals
{
    public class SavingsGoalDto
    {
        public int Id { get; set; }
        public string Name { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public decimal TargetAmount { get; set; }
        public decimal ContributedAmount { get; set; }
        public decimal LegacyAccountBalance { get; set; }
        public decimal TotalContributedAmount { get; set; }
        public decimal LinkedCertificatesBalance { get; set; }
        public decimal LinkedGoldBalance { get; set; }
        public decimal TotalProgressAmount { get; set; }
        public int? LegacySavingsAccountId { get; set; }
        public DateTime? TargetDate { get; set; }
        public DateTime CreatedAt { get; set; }
        public List<GoalLinkedCertificateDto> LinkedCertificates { get; set; } = new();
        public List<GoalLinkedGoldDto> LinkedGoldAccounts { get; set; } = new();
    }

    public class GoalLinkedGoldDto
    {
        public int GoldAccountId { get; set; }
        public string GoldAccountName { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public string? MetalKarat { get; set; }
        public decimal? MetalWeightGrams { get; set; }
        public decimal GoldCurrentValue { get; set; }
        public decimal EffectiveContribution { get; set; }
        public int SharedAcrossGoalsCount { get; set; }
    }

    public class CreateSavingsGoalDto
    {
        public string Name { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public decimal TargetAmount { get; set; }
        public decimal InitialContributedAmount { get; set; } = 0m;
        public string FundingSource { get; set; } = "none"; // none | from_account | external
        public int? SourceAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
        public string? IdempotencyKey { get; set; }
        public DateTime? TargetDate { get; set; }
    }

    public class UpdateSavingsGoalDto
    {
        public string Name { get; set; } = string.Empty;
        public decimal TargetAmount { get; set; }
        public decimal? ContributedAmount { get; set; }
        public DateTime? TargetDate { get; set; }
        public bool ClearTargetDate { get; set; } = false;
    }

    public class AddGoalContributionDto
    {
        public decimal Amount { get; set; }
        public int? SourceAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
        public string? Note { get; set; }
        public string? IdempotencyKey { get; set; }
        public DateTime? Date { get; set; }
        public bool IsExternalInitial { get; set; } = false;
    }

    public class TopUpGoalDto
    {
        public decimal Amount { get; set; }
        public int? SourceAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
        public bool IsExternalInitial { get; set; } = false;
        public DateTime? Date { get; set; }
        public string? Note { get; set; }
        public string? IdempotencyKey { get; set; }
    }

    public class WithdrawGoalDto
    {
        public decimal Amount { get; set; }
        public int DestinationAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
        public DateTime? Date { get; set; }
        public string? Note { get; set; }
        public string? IdempotencyKey { get; set; }
    }

    public class SpendGoalDto
    {
        public decimal Amount { get; set; }
        public int CategoryId { get; set; }
        public DateTime? Date { get; set; }
        public string? Note { get; set; }
        public string? IdempotencyKey { get; set; }
    }

    public class DeleteSavingsGoalDto
    {
        public int? DestinationAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
    }

    public class SavingsGoalTransactionDto
    {
        public int Id { get; set; }
        public int SavingsGoalId { get; set; }
        public string Type { get; set; } = "top_up"; // top_up | withdraw | spend | external_initial | legacy_in | legacy_out
        public string SourceKind { get; set; } = "goal_ledger"; // goal_ledger | legacy_account
        public bool IsReversible { get; set; } = true;
        public decimal Amount { get; set; }
        public string Currency { get; set; } = "EGP";
        public int? SourceAccountId { get; set; }
        public string? SourceAccountName { get; set; }
        public decimal? SourceAmount { get; set; }
        public string? SourceCurrency { get; set; }
        public decimal ExchangeRate { get; set; } = 1.0m;
        public int? CategoryId { get; set; }
        public string? CategoryNameAr { get; set; }
        public string? CategoryNameEn { get; set; }
        public int? WalletTransactionId { get; set; }
        public DateTime Date { get; set; }
        public string? Note { get; set; }
        public DateTime CreatedAt { get; set; }
    }
}
