using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.Certificates;

namespace Mahfazti.Core.Interfaces
{
    public interface ICertificateService
    {
        Task<CertificatePreviewDto> PreviewCertificateAsync(string userId, CreateCertificateDto dto);
        Task<CertificateDetailsDto> CreateCertificateAsync(string userId, CreateCertificateDto dto);
        Task<CertificateDetailsDto> GetCertificateDetailsAsync(string userId, int accountId);
        Task<CertificateDetailsDto> UpdateCertificateAsync(string userId, int accountId, UpdateCertificateDto dto);
        Task<CertificatePayoutDto> RecordIncomeAsync(string userId, int accountId, RecordCertificateIncomeDto dto);
        Task<CertificatePayoutDto> UpdateIncomeAsync(string userId, int accountId, int payoutId, UpdateCertificateIncomeDto dto);
        Task<bool> DeleteIncomeAsync(string userId, int accountId, int payoutId);
        Task<CertificateDetailsDto> DeleteSubscriptionAsync(string userId, int accountId);
        Task<CertificateDetailsDto> AcknowledgeMaturityAsync(string userId, int accountId);
        Task<CertificateDetailsDto> TransferMaturedPrincipalToGoalAsync(string userId, int accountId, TransferMaturedPrincipalDto dto);
        Task<CertificateDetailsDto> LinkCertificateToGoalAsync(string userId, int accountId, int goalAccountId, string? targetKind = null);
        Task<CertificateDetailsDto> UnlinkCertificateFromGoalAsync(string userId, int accountId, int goalAccountId, string? targetKind = null);
        Task<List<CertificateUpcomingItemDto>> GetUpcomingCertificatePayoutsAsync(string userId);
        Task<int> ProcessDueAutoPayoutsAsync(DateTime? asOfUtc = null);
    }
}
