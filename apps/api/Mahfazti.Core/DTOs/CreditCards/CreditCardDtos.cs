using System;
using System.Collections.Generic;

namespace Mahfazti.Core.DTOs.CreditCards
{
    public class CreditCardStatementDto
    {
        public int Id { get; set; }
        public int AccountId { get; set; }
        public DateTime CycleStartDate { get; set; }
        public DateTime ClosingDate { get; set; }
        public DateTime DueDate { get; set; }
        public decimal StatementAmount { get; set; }
        public decimal PaidAmount { get; set; }
        public decimal RemainingAmount { get; set; }
        public string Status { get; set; } = "unpaid"; // paid_in_full | partially_paid | unpaid | overdue
        public string? Note { get; set; }
    }

    public class CreditCardInstallmentItemDto
    {
        public int Id { get; set; }
        public int PlanId { get; set; }
        public int InstallmentNumber { get; set; }
        public DateTime DueDate { get; set; }
        public decimal Amount { get; set; }
        public decimal PaidAmount { get; set; }
        public decimal RemainingAmount { get; set; }
        public string Status { get; set; } = "upcoming"; // upcoming | billed | paid
        public DateTime? PaidDate { get; set; }
    }

    public class CreditCardInstallmentPlanDto
    {
        public int Id { get; set; }
        public int AccountId { get; set; }
        public string Title { get; set; } = string.Empty;
        public decimal TotalAmount { get; set; }
        public int InstallmentCount { get; set; }
        public decimal MonthlyAmount { get; set; }
        public decimal InterestAmount { get; set; }
        public DateTime PurchaseDate { get; set; }
        public DateTime StartDate { get; set; }
        public string Mode { get; set; } = "already_included";
        public int? LinkedPurchaseTransactionId { get; set; }
        public string? Note { get; set; }
        public decimal RemainingAmount { get; set; }
        public int RemainingCount { get; set; }
        public List<CreditCardInstallmentItemDto> Items { get; set; } = new();
    }

    public class CreditCardUpcomingItemDto
    {
        public string Kind { get; set; } = "statement_due"; // statement_due | installment_due
        public int AccountId { get; set; }
        public string AccountName { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public string Title { get; set; } = string.Empty;
        public decimal Amount { get; set; }
        public DateTime DueDate { get; set; }
        public int? ReferenceId { get; set; }
    }

    public class CreditCardDetailsDto
    {
        public int AccountId { get; set; }
        public string Name { get; set; } = string.Empty;
        public string Currency { get; set; } = "EGP";
        public decimal CreditLimit { get; set; }
        public decimal TotalYouOwe { get; set; }
        public decimal AvailableCredit { get; set; }
        public decimal CreditUsed { get; set; }
        public bool CreditBalanceConfirmed { get; set; }
        public int? BillingDay { get; set; }
        public int? DueDay { get; set; }
        public decimal? MinPaymentPercentage { get; set; }
        public int? DefaultPaymentAccountId { get; set; }
        public string? DefaultPaymentAccountName { get; set; }
        public string? DefaultPaymentAccountCurrency { get; set; }
        public bool DefaultPaymentAccountValid { get; set; }
        public CreditCardStatementDto? CurrentStatement { get; set; }
        public List<CreditCardStatementDto> Statements { get; set; } = new();
        public decimal CurrentCyclePurchases { get; set; }
        public decimal DueFromInstallments { get; set; }
        public decimal FutureInstallmentsTotal { get; set; }
        public DateTime? NextPaymentDueDate { get; set; }
        public decimal NextPaymentDueAmount { get; set; }
        public List<CreditCardInstallmentPlanDto> InstallmentPlans { get; set; } = new();
        public List<CreditCardUpcomingItemDto> UpcomingItems { get; set; } = new();
    }

    public class AddCreditCardStatementDto
    {
        public DateTime? CycleStartDate { get; set; }
        public DateTime ClosingDate { get; set; }
        public DateTime DueDate { get; set; }
        public decimal StatementAmount { get; set; }
        public bool IsPaid { get; set; } = false;
        public string? Note { get; set; }
    }

    public class TrackInstallmentDto
    {
        public string Title { get; set; } = string.Empty;
        public decimal TotalAmount { get; set; }
        public int InstallmentCount { get; set; }
        public decimal InterestAmount { get; set; } = 0m;
        public DateTime? PurchaseDate { get; set; }
        public DateTime StartDate { get; set; }
        public string Mode { get; set; } = "already_included"; // already_included | add_purchase
        public int? CategoryId { get; set; }
        public string? Note { get; set; }
    }

    public class UpdateInstallmentDto
    {
        public string Title { get; set; } = string.Empty;
        public decimal TotalAmount { get; set; }
        public int InstallmentCount { get; set; }
        public decimal InterestAmount { get; set; } = 0m;
        public DateTime StartDate { get; set; }
        public string? Note { get; set; }
    }

    public class PayCreditCardDto
    {
        public int FromAccountId { get; set; }
        public decimal AmountInCardCurrency { get; set; }
        public decimal? ExchangeRate { get; set; }
        public DateTime? TransactionDate { get; set; }
        public string? Note { get; set; }
        public int? StatementId { get; set; }
        public int? InstallmentItemId { get; set; }
    }

    public class PayCreditCardResultDto
    {
        public int TransactionId { get; set; }
        public int FromAccountId { get; set; }
        public string FromCurrency { get; set; } = "EGP";
        public decimal SourceAmountDeducted { get; set; }
        public int CreditCardAccountId { get; set; }
        public string CardCurrency { get; set; } = "EGP";
        public decimal CardDebtReduced { get; set; }
        public decimal ExecutionExchangeRate { get; set; }
        public decimal RemainingCardDebt { get; set; }
        public decimal RemainingAvailableCredit { get; set; }
    }

    public class UpdateAvailableCreditDto
    {
        public decimal NewAvailableCredit { get; set; }
        public string? Note { get; set; }
        public DateTime? TransactionDate { get; set; }
        public bool ConfirmOnly { get; set; } = false;
    }

    public class SplitExistingCreditBalanceDto
    {
        public decimal? PreviousStatementAmount { get; set; }
        public bool PreviousStatementPaid { get; set; } = false;
        public DateTime? ClosingDate { get; set; }
        public DateTime? DueDate { get; set; }
        public List<TrackInstallmentDto>? InstallmentPlans { get; set; }
    }

    public class SetDefaultPaymentAccountDto
    {
        public int? DefaultPaymentAccountId { get; set; }
    }
}
