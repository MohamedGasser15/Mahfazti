import 'package:dio/dio.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/features/wallet/data/models/certificate_models.dart';

class CertificateRepository {
  final ApiService _apiService = ApiService();

  Future<CertificatePreviewModel> previewCertificate({
    required String name,
    String? institutionId,
    required String currency,
    required double principalAmount,
    required double annualYieldRate,
    required DateTime startDate,
    DateTime? firstPayoutDate,
    DateTime? maturityDate,
    required String payoutFrequency,
    required int depositAccountId,
    required bool autoAddIncome,
    required String fundingSource,
    int? sourceAccountId,
    double? exchangeRate,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.certificatePreview,
        {
          'name': name.trim(),
          if (institutionId != null) 'institutionId': institutionId,
          'currency': currency,
          'principalAmount': principalAmount,
          'annualYieldRate': annualYieldRate,
          'startDate': formatCertificateCalendarDateIso(startDate),
          if (firstPayoutDate != null)
            'firstPayoutDate': formatCertificateCalendarDateIso(firstPayoutDate),
          if (maturityDate != null)
            'maturityDate': formatCertificateCalendarDateIso(maturityDate),
          'payoutFrequency': payoutFrequency,
          'depositAccountId': depositAccountId,
          'autoAddIncome': autoAddIncome,
          'fundingSource': fundingSource,
          if (sourceAccountId != null) 'sourceAccountId': sourceAccountId,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        return CertificatePreviewModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to preview certificate.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> createCertificate({
    required String name,
    String? institutionId,
    required String currency,
    required double principalAmount,
    required double annualYieldRate,
    required DateTime startDate,
    DateTime? firstPayoutDate,
    DateTime? maturityDate,
    required String payoutFrequency,
    required int depositAccountId,
    required bool autoAddIncome,
    required String fundingSource,
    int? sourceAccountId,
    double? exchangeRate,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.certificates,
        {
          'name': name.trim(),
          if (institutionId != null) 'institutionId': institutionId,
          'currency': currency,
          'principalAmount': principalAmount,
          'annualYieldRate': annualYieldRate,
          'startDate': formatCertificateCalendarDateIso(startDate),
          if (firstPayoutDate != null)
            'firstPayoutDate': formatCertificateCalendarDateIso(firstPayoutDate),
          if (maturityDate != null)
            'maturityDate': formatCertificateCalendarDateIso(maturityDate),
          'payoutFrequency': payoutFrequency,
          'depositAccountId': depositAccountId,
          'autoAddIncome': autoAddIncome,
          'fundingSource': fundingSource,
          if (sourceAccountId != null) 'sourceAccountId': sourceAccountId,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to create certificate.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> getDetails(String accountId) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.certificateDetails(accountId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to load certificate details.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> updateCertificate({
    required String accountId,
    String? name,
    double? annualYieldRate,
    String? payoutFrequency,
    int? depositAccountId,
    bool? autoAddIncome,
    bool? subscriptionActive,
    DateTime? firstPayoutDate,
    DateTime? maturityDate,
    bool clearMaturityDate = false,
    String? note,
  }) async {
    try {
      final response = await _apiService.put(
        ApiEndpoints.certificateById(accountId),
        {
          if (name != null) 'name': name.trim(),
          if (annualYieldRate != null) 'annualYieldRate': annualYieldRate,
          if (payoutFrequency != null) 'payoutFrequency': payoutFrequency,
          if (depositAccountId != null) 'depositAccountId': depositAccountId,
          if (autoAddIncome != null) 'autoAddIncome': autoAddIncome,
          if (subscriptionActive != null)
            'subscriptionActive': subscriptionActive,
          if (firstPayoutDate != null)
            'firstPayoutDate': formatCertificateCalendarDateIso(firstPayoutDate),
          if (maturityDate != null)
            'maturityDate': formatCertificateCalendarDateIso(maturityDate),
          if (clearMaturityDate) 'clearMaturityDate': true,
          if (note != null) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to update certificate.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificatePayoutModel> recordIncome({
    required String accountId,
    required double amount,
    int? depositAccountId,
    DateTime? scheduledDate,
    DateTime? paidDate,
    double? exchangeRate,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.certificatePayouts(accountId),
        {
          'amount': amount,
          if (depositAccountId != null) 'depositAccountId': depositAccountId,
          if (scheduledDate != null)
            'scheduledDate': formatCertificateCalendarDateIso(scheduledDate),
          if (paidDate != null)
            'paidDate': formatCertificateCalendarDateIso(paidDate),
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificatePayoutModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to record income.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificatePayoutModel> updateIncome({
    required String accountId,
    required int payoutId,
    required double amount,
    required int depositAccountId,
    DateTime? paidDate,
    double? exchangeRate,
    String? note,
  }) async {
    try {
      final response = await _apiService.put(
        ApiEndpoints.certificatePayoutById(accountId, payoutId),
        {
          'amount': amount,
          'depositAccountId': depositAccountId,
          if (paidDate != null)
            'paidDate': formatCertificateCalendarDateIso(paidDate),
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificatePayoutModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to update income.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<void> deleteIncome({
    required String accountId,
    required int payoutId,
  }) async {
    try {
      final response = await _apiService.delete(
        ApiEndpoints.certificatePayoutById(accountId, payoutId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return;
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to delete income.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> acknowledgeMaturity(String accountId) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.certificateAcknowledgeMaturity(accountId),
        {},
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to acknowledge certificate maturity.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> transferMaturedPrincipalToGoal({
    required String accountId,
    required int toAccountId,
    required double amount,
    double? expectedAvailablePrincipal,
    String? idempotencyKey,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.certificateTransferToGoal(accountId),
        {
          'toAccountId': toAccountId,
          'amount': amount,
          if (expectedAvailablePrincipal != null)
            'expectedAvailablePrincipal': expectedAvailablePrincipal,
          if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
            'idempotencyKey': idempotencyKey.trim(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to transfer matured certificate principal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> linkToGoal({
    required String accountId,
    required int goalAccountId,
    String targetKind = 'savings_goal',
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.certificateGoalLinks(accountId),
        {
          'goalAccountId': goalAccountId,
          if (targetKind == 'savings_goal') 'savingsGoalId': goalAccountId,
          'targetKind': targetKind,
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to link certificate to savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> unlinkFromGoal({
    required String accountId,
    required int goalAccountId,
    String targetKind = 'savings_goal',
  }) async {
    try {
      final response = await _apiService.delete(
        '${ApiEndpoints.certificateGoalLinkById(accountId, goalAccountId)}?targetKind=$targetKind',
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to unlink certificate from savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CertificateDetailsModel> deleteSubscription(String accountId) async {
    try {
      final response = await _apiService.delete(
        ApiEndpoints.certificateSubscription(accountId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CertificateDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to delete subscription.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<List<CertificateUpcomingItemModel>> getUpcomingItems() async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.certificateUpcoming,
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final list = response.data['data'] as List<dynamic>? ?? const [];
        return list
            .whereType<Map<String, dynamic>>()
            .map(CertificateUpcomingItemModel.fromJson)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }
}
