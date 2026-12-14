import 'package:dio/dio.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';

class SavingsGoalRepository {
  final ApiService _apiService = ApiService();

  DataScope goalsScope({String? displayCurrency}) => DataScope(
        userScope: WalletCacheService.resolveCurrentUserScope(),
        resource: 'savings_goals',
        displayCurrency:
            displayCurrency ??
            (SharedPrefs.currency ?? SharedPrefs.currencyNotifier.value),
      );

  Stream<ResourceState<List<SavingsGoalModel>>> loadGoalsSwr({
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
    bool forceRefresh = false,
  }) {
    final scope = goalsScope(displayCurrency: displayCurrency);
    return SharedDataLayer.instance.loadAndRefresh<List<SavingsGoalModel>>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: getGoals,
      decoder: (json) {
        final raw = json['goals'] as List<dynamic>? ?? const [];
        return raw
            .whereType<Map<String, dynamic>>()
            .map(SavingsGoalModel.fromJson)
            .toList();
      },
      encoder: (goals) => {
        'goals': goals.map((g) => g.toJson()).toList(),
      },
    );
  }

  Future<List<SavingsGoalModel>> getGoals() async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.savingsGoals,
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final raw = response.data['data'] as List<dynamic>? ?? const [];
        return raw
            .whereType<Map<String, dynamic>>()
            .map(SavingsGoalModel.fromJson)
            .toList();
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to load savings goals.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> createGoal({
    required String name,
    required String currency,
    required double targetAmount,
    double initialContributedAmount = 0.0,
    DateTime? targetDate,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.savingsGoals,
        {
          'name': name.trim(),
          'currency': currency,
          'targetAmount': targetAmount,
          'initialContributedAmount': initialContributedAmount,
          if (targetDate != null)
            'targetDate':
                DateTime.utc(targetDate.year, targetDate.month, targetDate.day)
                    .toIso8601String(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to create savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> updateGoal({
    required int id,
    required String name,
    required double targetAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
  }) async {
    try {
      final response = await _apiService.put(
        ApiEndpoints.savingsGoalById(id),
        {
          'name': name.trim(),
          'targetAmount': targetAmount,
          if (clearTargetDate) 'clearTargetDate': true,
          if (!clearTargetDate && targetDate != null)
            'targetDate':
                DateTime.utc(targetDate.year, targetDate.month, targetDate.day)
                    .toIso8601String(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to update savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> addContribution({
    required int id,
    required double amount,
    int? sourceAccountId,
    double? exchangeRate,
    String? note,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.savingsGoalContributions(id),
        {
          'amount': amount,
          if (sourceAccountId != null) 'sourceAccountId': sourceAccountId,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to record goal contribution.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> getGoalById(int id) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.savingsGoalById(id),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to load savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<List<SavingsGoalTransactionModel>> getTransactions(int goalId) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.savingsGoalTransactions(goalId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final raw = response.data['data'] as List<dynamic>? ?? const [];
        return raw
            .whereType<Map<String, dynamic>>()
            .map(SavingsGoalTransactionModel.fromJson)
            .toList();
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to load goal transactions.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> topUpGoal({
    required int goalId,
    required double amount,
    int? sourceAccountId,
    double? exchangeRate,
    bool isExternalInitial = false,
    DateTime? date,
    String? note,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.savingsGoalTopUp(goalId),
        {
          'amount': amount,
          if (sourceAccountId != null) 'sourceAccountId': sourceAccountId,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          'isExternalInitial': isExternalInitial,
          if (date != null) 'date': date.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
            'idempotencyKey': idempotencyKey.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ?? 'Failed to top up savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> withdrawFromGoal({
    required int goalId,
    required double amount,
    required int destinationAccountId,
    double? exchangeRate,
    DateTime? date,
    String? note,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.savingsGoalWithdraw(goalId),
        {
          'amount': amount,
          'destinationAccountId': destinationAccountId,
          if (exchangeRate != null && exchangeRate > 0)
            'exchangeRate': exchangeRate,
          if (date != null) 'date': date.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
            'idempotencyKey': idempotencyKey.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to withdraw from savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> spendFromGoal({
    required int goalId,
    required double amount,
    required int categoryId,
    DateTime? date,
    String? note,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.savingsGoalSpend(goalId),
        {
          'amount': amount,
          'categoryId': categoryId,
          if (date != null) 'date': date.toUtc().toIso8601String(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
            'idempotencyKey': idempotencyKey.trim(),
        },
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to record spend from savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> reverseTransaction({
    required int goalId,
    required int transactionId,
  }) async {
    try {
      final response = await _apiService.delete(
        ApiEndpoints.savingsGoalReverseTransaction(goalId, transactionId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to reverse goal transaction.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<bool> deleteGoal({
    required int goalId,
    int? destinationAccountId,
    double? exchangeRate,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        if (destinationAccountId != null)
          'destinationAccountId': destinationAccountId,
        if (exchangeRate != null && exchangeRate > 0)
          'exchangeRate': exchangeRate,
      };
      final response = await _apiService.delete(
        ApiEndpoints.savingsGoalById(goalId),
        queryParams: queryParams.isEmpty ? null : queryParams,
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return true;
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to delete savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> linkGold({
    required int goalId,
    required int goldAccountId,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.savingsGoalLinkGold(goalId, goldAccountId),
        {},
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to link gold to savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<SavingsGoalModel> unlinkGold({
    required int goalId,
    required int goldAccountId,
  }) async {
    try {
      final response = await _apiService.delete(
        ApiEndpoints.savingsGoalLinkGold(goalId, goldAccountId),
        requiresAuth: true,
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        WalletDataSyncService.notifyDataChanged();
        return SavingsGoalModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }
      throw Exception(
        response.data['message']?.toString() ??
            'Failed to unlink gold from savings goal.',
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }
}
