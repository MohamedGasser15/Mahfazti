using System;
using System.Collections.Generic;

namespace Mahfazti.Core.DTOs.Certificates
{
    public class CreateCertificateDto
    {
        public string Name { get; set; } = string.Empty;
        public string? InstitutionId { get; set; }
        public string Currency { get; set; } = "EGP";
        public decimal PrincipalAmount { get; set; }
        public decimal AnnualYieldRate { get; set; }
        public DateTime StartDate { get; set; }
        public DateTime? FirstPayoutDate { get; set; }
        public DateTime? MaturityDate { get; set; }
        public string PayoutFrequency { get; set; } = "monthly"; // weekly | monthly | quarterly | semi_annual | annual
        public int DepositAccountId { get; set; }
        public bool AutoAddIncome { get; set; } = true;
        public string FundingSource { get; set; } = "already_in_bank"; // from_account | already_in_bank
        public int? SourceAccountId { get; set; }
        public decimal? ExchangeRate { get; set; }
        public string? Note { get; set; }
    }

    public class CertificatePreviewDto
    {
        public decimal PrincipalAmount { get; set; }
        public string Currency { get; set; } = "EGP";
        public decimal AnnualYieldRate { get; set; }
        public string PayoutFrequency { get; set; } = "monthly";
        public decimal ExpectedPayoutPerPeriod { get; set; }
        public decimal ExpectedMonthlyEquivalent { get; set; }
        public DateTime FirstExpectedPayoutDate { get; set; }
        public DateTime? MaturityDate { get; set; }
        public int DepositAccountId { get; set; }
        public string DepositAccountName { get; set; } = string.Empty;
        public string DepositAccountCurrency { get; set; } = "EGP";
        public string FundingSource { get; set; } = "already_in_bank";
        public int? SourceAccountId { get; set; }
        public string? SourceAccountName { get; set; }
        public string? SourceAccountCurrency { get; set; }
        public decimal? SourceDeductionAmount { get; set; }
        public decimal ExecutionExchangeRate { get; set; } = 1.0m;
        public decimal NetWorthImpactInCertCurrency { get; set; }
    }

    public class UpdateCertificateDto
    {
        public string? Name { get; set; }
        public decimal? AnnualYieldRate { get; set; }
        public string? PayoutFrequency { get; set; }
        public int? DepositAccountId { get; set; }
        public bool? AutoAddIncome { get; set; }
        public bool? SubscriptionActive { get; set; }
        public DateTime? FirstPayoutDate { get; set; }
        public DateTime? MaturityDate { get; set; }
        public bool ClearMaturityDate { get; set; }
        public string? Note { get; set; }
    }

    public class RecordCertificateIncomeDto
    {
        public decimal Amount { get; set; }
        public int? DepositAccountId { get; set; }
        public DateTime? ScheduledDate { get; set; }
        public DateTime? PaidDate { get; set; }
        public decimal? ExchangeRate { get; set; }
        public string? Note { get; set; }
    }

    public class UpdateCertificateIncomeDto
    {
        public decimal Amount { get; set; }
        public int DepositAccountId { get; set; }
        public DateTime? PaidDate { get; set; }
        public decimal? ExchangeRate { get; set; }
        public string? Note { get; set; }
    }

    public class CertificatePayoutDto
    {
        public int Id { get; set; }
        public int CertificateAccountId { get; set; }
        public int DepositAccountId { get; set; }
        public string DepositAccountName { get; set; } = string.Empty;
        public string DepositAccountCurrency { get; set; } = "EGP";
        public DateTime ScheduledDate { get; set; }
        public DateTime PaidDate { get; set; }
        public decimal Amount { get; set; }
        public decimal DepositedAmount { get; set; }
        public decimal ExchangeRate { get; set; }
        public string Source { get; set; } = "manual"; // auto | manual
        public int? WalletTransactionId { get; set; }
        public string? Note { get; set; }
    }

    public class CertificateDetailsDto
    {
        public int AccountId { get; set; }
        public string Name { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public string? InstitutionId { get; set; }
        public string? InstitutionNameAr { get; set; }
        public string? InstitutionNameEn { get; set; }
        public decimal PrincipalAmount { get; set; }
        public decimal AnnualYieldRate { get; set; }
        public string PayoutFrequency { get; set; } = "monthly";
        public decimal ExpectedPayoutPerPeriod { get; set; }
        public decimal ExpectedMonthlyEquivalent { get; set; }
        public DateTime? StartedDate { get; set; }
        public DateTime? NextExpectedDate { get; set; }
        public DateTime? MaturityDate { get; set; }
        public bool IsMatured { get; set; }
        public bool MaturityAcknowledged { get; set; }
        public bool IsDueToday { get; set; }
        public string LifecycleStatus { get; set; } = "active"; // active | matured | stopped
        public int? DepositAccountId { get; set; }
        public string? DepositAccountName { get; set; }
        public string? DepositAccountCurrency { get; set; }
        public bool DepositAccountValid { get; set; }
        public bool AutoAddIncome { get; set; }
        public bool SubscriptionActive { get; set; }
        public decimal TotalEarned { get; set; }
        public string? Note { get; set; }
        public List<CertificatePayoutDto> PaymentHistory { get; set; } = new();
        public List<CertificateLinkedGoalDto> LinkedGoals { get; set; } = new();
    }

    public class CertificateLinkedGoalDto
    {
        public int GoalAccountId { get; set; }
        public string TargetKind { get; set; } = "savings_goal"; // savings_goal | legacy_account
        public string GoalName { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public decimal GoalBalance { get; set; }
        public decimal? TargetSavingsGoal { get; set; }
        public decimal LinkedPrincipalContribution { get; set; }
        public int SharedAcrossGoalsCount { get; set; } = 1;
    }

    public class LinkCertificateToGoalDto
    {
        public int GoalAccountId { get; set; }
        public int? SavingsGoalId { get; set; }
        public string? TargetKind { get; set; } // savings_goal | legacy_account
    }

    public class CertificateUpcomingItemDto
    {
        public int CertificateAccountId { get; set; }
        public string CertificateName { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public decimal PrincipalAmount { get; set; }
        public decimal AnnualYieldRate { get; set; }
        public string PayoutFrequency { get; set; } = "monthly";
        public decimal ExpectedAmount { get; set; }
        public decimal ExpectedMonthlyEquivalent { get; set; }
        public DateTime NextExpectedDate { get; set; }
        public DateTime? MaturityDate { get; set; }
        public bool IsDueToday { get; set; }
        public int? DepositAccountId { get; set; }
        public string? DepositAccountName { get; set; }
        public bool AutoAddIncome { get; set; }
    }

    public class TransferMaturedPrincipalDto
    {
        public int ToAccountId { get; set; }
        public decimal Amount { get; set; }
        public decimal? ExpectedAvailablePrincipal { get; set; }
        public string? IdempotencyKey { get; set; }
        public string? Note { get; set; }
    }
}
