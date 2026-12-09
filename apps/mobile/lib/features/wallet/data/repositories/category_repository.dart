import 'package:dio/dio.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/mock_backend_engine.dart';
import 'package:my_wallet/core/utils/api_error_handler.dart';
import 'package:my_wallet/features/wallet/data/models/category_model.dart';

class CategoryRepository {
  final ApiService _apiService = ApiService();
  static List<Category>? cachedCategories;

  bool get _useMock =>
      (AppConstants.useMockBackend || AppConstants.isTestingEnvironment) &&
      !_apiService.hasTestingDio;

  Future<List<Category>> getAllCategories() async {
    if (_useMock) {
      return MockBackendEngine.instance.getCategories();
    }

    try {
      final response = await _apiService.get(
        ApiEndpoints.categories,
        requiresAuth: true,
      );
      final List data = response.data;
      final cats = data.map((json) => Category.fromJson(json)).toList();
      cachedCategories = List<Category>.unmodifiable(cats);
      return cats;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<Category> createCategory(String nameAr, String nameEn) async {
    if (_useMock) {
      return MockBackendEngine.instance.createCategory(nameAr, nameEn);
    }

    try {
      final response = await _apiService.post(ApiEndpoints.categories, {
        'nameAr': nameAr,
        'nameEn': nameEn,
      }, requiresAuth: true);
      cachedCategories = null;
      return Category.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<Category> updateCategory(int id, String nameAr, String nameEn) async {
    if (_useMock) {
      return MockBackendEngine.instance.updateCategory(id, nameAr, nameEn);
    }

    try {
      final response = await _apiService.put(
        '${ApiEndpoints.categoryById}$id',
        {'id': id, 'nameAr': nameAr, 'nameEn': nameEn},
        requiresAuth: true,
      );
      cachedCategories = null;
      return Category.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }

  Future<void> deleteCategory(int id) async {
    if (_useMock) {
      return MockBackendEngine.instance.deleteCategory(id);
    }

    try {
      await _apiService.delete(
        '${ApiEndpoints.categoryById}$id',
        requiresAuth: true,
      );
      cachedCategories = null;
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.getErrorMessage(e));
    }
  }
}
