import 'package:dio/dio.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/features/wallet/data/models/credit_card_models.dart';

class CreditCardRepository {
  final ApiService _apiService = ApiService();

  Future<CreditCardDetailsModel> getDetails(String accountId) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.creditCardDetails(accountId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        return CreditCardDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to load credit card details.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CreditCardStatementModel> addStatementBill({
    required String accountId,
    required DateTime closingDate,
    required DateTime dueDate,
    required double statementAmount,
    DateTime? cycleStartDate,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.creditCardStatements(accountId),
        {
          if (cycleStartDate != null)
            'cycleStartDate': cycleStartDate.toUtc().toIso8601String(),
          'closingDate': closingDate.toUtc().toIso8601String(),
          'dueDate': dueDate.toUtc().toIso8601String(),
          'statementAmount': statementAmount,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CreditCardStatementModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to save statement bill.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CreditCardInstallmentPlanModel> trackInstallment({
    required String accountId,
    required String title,
    required double totalAmount,
    required int installmentCount,
    double interestAmount = 0.0,
    DateTime? purchaseDate,
    required DateTime startDate,
    required String mode, // already_included | add_purchase
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.creditCardInstallments(accountId),
        {
          'title': title.trim(),
          'totalAmount': totalAmount,
          'installmentCount': installmentCount,
          'interestAmount': interestAmount,
          if (purchaseDate != null)
            'purchaseDate': purchaseDate.toUtc().toIso8601String(),
          'startDate': startDate.toUtc().toIso8601String(),
          'mode': mode,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CreditCardInstallmentPlanModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to track installment.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CreditCardInstallmentPlanModel> updateInstallment({
    required String accountId,
    required int planId,
    required String title,
    required double totalAmount,
    required int installmentCount,
    double interestAmount = 0.0,
    required DateTime startDate,
    String? note,
  }) async {
    try {
      final response = await _apiService.put(
        ApiEndpoints.creditCardInstallmentById(accountId, planId),
        {
          'title': title.trim(),
          'totalAmount': totalAmount,
          'installmentCount': installmentCount,
          'interestAmount': interestAmount,
          'startDate': startDate.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CreditCardInstallmentPlanModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to update installment.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<void> deleteInstallment({
    required String accountId,
    required int planId,
  }) async {
    try {
      final response = await _apiService.delete(
        ApiEndpoints.creditCardInstallmentById(accountId, planId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return;
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to delete installment.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<Map<String, dynamic>> payCard({
    required String accountId,
    required int fromAccountId,
    required double amountInCardCurrency,
    double? exchangeRate,
    DateTime? transactionDate,
    String? note,
    int? statementId,
    int? installmentItemId,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.creditCardPay(accountId),
        {
          'fromAccountId': fromAccountId,
          'amountInCardCurrency': amountInCardCurrency,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (transactionDate != null)
            'transactionDate': transactionDate.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          if (statementId != null) 'statementId': statementId,
          if (installmentItemId != null) 'installmentItemId': installmentItemId,
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return response.data['data'] as Map<String, dynamic>;
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to pay credit card.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CreditCardDetailsModel> updateAvailableCredit({
    required String accountId,
    required double newAvailableCredit,
    String? note,
    bool confirmOnly = false,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.creditCardAdjustAvailable(accountId),
        {
          'newAvailableCredit': newAvailableCredit,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          'confirmOnly': confirmOnly,
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CreditCardDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to update available credit.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CreditCardDetailsModel> setDefaultPaymentAccount({
    required String accountId,
    int? defaultPaymentAccountId,
  }) async {
    try {
      final response = await _apiService.put(
        ApiEndpoints.creditCardDefaultPaymentAccount(accountId),
        {'defaultPaymentAccountId': defaultPaymentAccountId},
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CreditCardDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to update default payment account.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<CreditCardDetailsModel> splitExistingBalance({
    required String accountId,
    double? previousStatementAmount,
    bool previousStatementPaid = false,
    DateTime? closingDate,
    DateTime? dueDate,
    List<Map<String, dynamic>>? installmentPlans,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.creditCardSplitBalance(accountId),
        {
          if (previousStatementAmount != null && previousStatementAmount > 0)
            'previousStatementAmount': previousStatementAmount,
          if (previousStatementAmount != null && previousStatementAmount > 0)
            'previousStatementPaid': previousStatementPaid,
          if (closingDate != null)
            'closingDate': closingDate.toUtc().toIso8601String(),
          if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
          if (installmentPlans != null && installmentPlans.isNotEmpty)
            'installmentPlans': installmentPlans,
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return CreditCardDetailsModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to split existing balance.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<List<CreditCardUpcomingItemModel>> getUpcomingItems() async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.creditCardUpcoming,
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final list = response.data['data'] as List<dynamic>? ?? const [];
        return list
            .whereType<Map<String, dynamic>>()
            .map(CreditCardUpcomingItemModel.fromJson)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }
}
