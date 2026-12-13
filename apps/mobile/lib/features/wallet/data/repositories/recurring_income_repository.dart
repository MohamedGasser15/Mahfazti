import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/models/recurring_income_models.dart';

class RecurringIncomeRepository {
  final ApiService _apiService;

  RecurringIncomeRepository({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  static String _formatCalendarDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DataScope overviewScope({
    int? accountId,
    int? month,
    int? year,
    String? displayCurrency,
  }) {
    final now = DateTime.now();
    final targetYear = year ?? now.year;
    final targetMonth = month ?? now.month;
    return DataScope(
      userScope: WalletCacheService.resolveCurrentUserScope(),
      resource: 'recurring_income',
      accountId: accountId?.toString() ?? 'all',
      periodKey: '${targetYear}_${targetMonth.toString().padLeft(2, '0')}',
      displayCurrency:
          displayCurrency ??
          (SharedPrefs.currency ?? SharedPrefs.currencyNotifier.value),
    );
  }

  Stream<ResourceState<RecurringIncomeOverview>> loadOverviewSwr({
    int? accountId,
    int? month,
    int? year,
    String? displayCurrency,
    RequestPriority priority = RequestPriority.normal,
    bool forceRefresh = false,
  }) {
    final scope = overviewScope(
      accountId: accountId,
      month: month,
      year: year,
      displayCurrency: displayCurrency,
    );
    return SharedDataLayer.instance.loadAndRefresh<RecurringIncomeOverview>(
      scope: scope,
      priority: priority,
      forceRefresh: forceRefresh,
      fetcher: () => getOverview(
        accountId: accountId,
        month: month,
        year: year,
      ),
      decoder: RecurringIncomeOverview.fromJson,
      encoder: (data) => data.toJson(),
    );
  }

  Future<RecurringIncomeOverview> getOverview({
    int? accountId,
    int? month,
    int? year,
  }) async {
    final query = <String, dynamic>{};
    if (accountId != null) query['accountId'] = accountId;
    if (month != null) query['month'] = month;
    if (year != null) query['year'] = year;

    final response = await _apiService.get(
      ApiEndpoints.recurringIncomes,
      queryParams: query.isEmpty ? null : query,
      requiresAuth: true,
    );
    return RecurringIncomeOverview.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<RecurringIncomeSource> createSource({
    required String name,
    int iconCode = 0,
    required double expectedAmount,
    required String currency,
    int? categoryId,
    required int depositAccountId,
    required String frequency,
    int? customInterval,
    String? customUnit,
    required DateTime nextExpectedDate,
    String recordingMode = 'manual',
    String? notes,
    bool recordTodayPayment = false,
    double? todayPaymentAmount,
    DateTime? todayPaymentDate,
    double? exchangeRate,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      'iconCode': iconCode,
      'expectedAmount': expectedAmount,
      'currency': currency,
      if (categoryId != null) 'categoryId': categoryId,
      'depositAccountId': depositAccountId,
      'frequency': frequency,
      if (customInterval != null) 'customInterval': customInterval,
      if (customUnit != null) 'customUnit': customUnit,
      'nextExpectedDate': _formatCalendarDate(nextExpectedDate),
      'recordingMode': recordingMode,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'recordTodayPayment': recordTodayPayment,
      if (todayPaymentAmount != null) 'todayPaymentAmount': todayPaymentAmount,
      if (todayPaymentDate != null)
        'todayPaymentDate': _formatCalendarDate(todayPaymentDate),
      if (exchangeRate != null) 'exchangeRate': exchangeRate,
    };

    final response = await _apiService.post(
      ApiEndpoints.recurringIncomes,
      body,
      requiresAuth: true,
    );
    WalletDataSyncService.notifyDataChanged();
    return RecurringIncomeSource.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<RecurringIncomeSource> updateSource({
    required int id,
    required String name,
    int iconCode = 0,
    required double expectedAmount,
    required String currency,
    int? categoryId,
    required int depositAccountId,
    required String frequency,
    int? customInterval,
    String? customUnit,
    required DateTime nextExpectedDate,
    String recordingMode = 'manual',
    String? notes,
  }) async {
    final body = <String, dynamic>{
      'name': name,
      'iconCode': iconCode,
      'expectedAmount': expectedAmount,
      'currency': currency,
      if (categoryId != null) 'categoryId': categoryId,
      'depositAccountId': depositAccountId,
      'frequency': frequency,
      if (customInterval != null) 'customInterval': customInterval,
      if (customUnit != null) 'customUnit': customUnit,
      'nextExpectedDate': _formatCalendarDate(nextExpectedDate),
      'recordingMode': recordingMode,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    final response = await _apiService.put(
      '${ApiEndpoints.recurringIncomes}/$id',
      body,
      requiresAuth: true,
    );
    WalletDataSyncService.notifyDataChanged();
    return RecurringIncomeSource.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<RecurringIncomeSource> toggleStatus({
    required int id,
    required bool isActive,
  }) async {
    final response = await _apiService.put(
      '${ApiEndpoints.recurringIncomes}/$id/status',
      {'isActive': isActive},
      requiresAuth: true,
    );
    WalletDataSyncService.notifyDataChanged();
    return RecurringIncomeSource.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<void> deleteSource({
    required int id,
    bool deletePastTransactions = false,
  }) async {
    await _apiService.delete(
      '${ApiEndpoints.recurringIncomes}/$id',
      queryParams: {'deletePastTransactions': deletePastTransactions},
      requiresAuth: true,
    );
    WalletDataSyncService.notifyDataChanged();
  }

  Future<RecurringIncomePayout> recordPayment({
    required int id,
    required double actualAmount,
    DateTime? paymentDate,
    double? exchangeRate,
    String? notes,
  }) async {
    final body = <String, dynamic>{
      'actualAmount': actualAmount,
      if (paymentDate != null) 'paymentDate': _formatCalendarDate(paymentDate),
      if (exchangeRate != null) 'exchangeRate': exchangeRate,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    final response = await _apiService.post(
      '${ApiEndpoints.recurringIncomes}/$id/record-payment',
      body,
      requiresAuth: true,
    );
    WalletDataSyncService.notifyDataChanged();
    return RecurringIncomePayout.fromJson(
      response.data as Map<String, dynamic>,
    );
  }
}
