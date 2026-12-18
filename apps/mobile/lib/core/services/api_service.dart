import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/constants/app_routes.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/utils/navigation_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';

enum _RefreshOutcome { refreshed, rejected, transientFailure }

class _RefreshResult {
  final _RefreshOutcome outcome;
  final DioException? error;

  const _RefreshResult(this.outcome, [this.error]);
}

class AuthDiagnosticEvent {
  final DateTime timestamp;
  final String method;
  final String path;
  final int? statusCode;
  final String failureType;
  final String? refreshOutcome;
  final String reason;

  const AuthDiagnosticEvent({
    required this.timestamp,
    required this.method,
    required this.path,
    this.statusCode,
    required this.failureType,
    this.refreshOutcome,
    required this.reason,
  });

  @override
  String toString() =>
      '${timestamp.toIso8601String()} $method $path '
      'status=${statusCode ?? '-'} type=$failureType '
      'refresh=${refreshOutcome ?? '-'} reason=$reason';
}

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  static const int _maxDiagnosticEvents = 50;

  late Dio _dio;
  bool _hasTestingDio = false;
  Future<_RefreshResult>? _refreshFuture;
  bool _isLoggingOut = false;
  final List<AuthDiagnosticEvent> _authDiagnostics = [];

  @visibleForTesting
  Dio? refreshDioForTesting;

  bool get hasTestingDio => _hasTestingDio;

  List<AuthDiagnosticEvent> get recentAuthDiagnostics =>
      List.unmodifiable(_authDiagnostics);

  void _recordAuthDiagnostic({
    required String method,
    required String path,
    int? statusCode,
    required String failureType,
    String? refreshOutcome,
    required String reason,
  }) {
    if (_authDiagnostics.length >= _maxDiagnosticEvents) {
      _authDiagnostics.removeAt(0);
    }
    _authDiagnostics.add(
      AuthDiagnosticEvent(
        timestamp: DateTime.now().toUtc(),
        method: method,
        path: path,
        statusCode: statusCode,
        failureType: failureType,
        refreshOutcome: refreshOutcome,
        reason: reason,
      ),
    );
  }

  @visibleForTesting
  set dioForTesting(Dio value) {
    _dio = value;
    _hasTestingDio = true;
    _attachAuthInterceptor(_dio);
  }

  @visibleForTesting
  void resetTestingDio() {
    _hasTestingDio = false;
  }

  @visibleForTesting
  void resetAuthStateForTesting() {
    _refreshFuture = null;
    _isLoggingOut = false;
    _authDiagnostics.clear();
  }

  @visibleForTesting
  Dio get dio => _dio;

  ApiService._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Content-Type': 'application/json; charset=UTF-8'},
      ),
    );

    _attachAuthInterceptor(_dio);

    // Logging (debug only)
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          // API traffic contains credentials and financial data; keep the
          // debug log to request/response metadata only.
          requestBody: false,
          responseBody: false,
          requestHeader: false,
          responseHeader: false,
        ),
      );
    }
  }

  void _attachAuthInterceptor(Dio target) {
    target.interceptors.removeWhere((i) => i is _AuthRefreshInterceptor);
    target.interceptors.add(_AuthRefreshInterceptor(this, target));
  }

  Options _authOptions(
    bool requiresAuth, {
    bool skipAuthRefresh = false,
    String? authorizationToken,
  }) {
    return Options(
      headers: authorizationToken == null || authorizationToken.isEmpty
          ? null
          : {'Authorization': 'Bearer $authorizationToken'},
      extra: {'requiresAuth': requiresAuth, 'skipAuthRefresh': skipAuthRefresh},
    );
  }

  Future<Response> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
  }) async {
    return await _dio.get(
      endpoint,
      queryParameters: queryParams,
      options: _authOptions(requiresAuth),
    );
  }

  Future<Response> post(
    String endpoint,
    dynamic body, {
    bool requiresAuth = false,
    bool skipAuthRefresh = false,
    String? authorizationToken,
  }) async {
    return await _dio.post(
      endpoint,
      data: body,
      options: _authOptions(
        requiresAuth,
        skipAuthRefresh: skipAuthRefresh,
        authorizationToken: authorizationToken,
      ),
    );
  }

  Future<Response> put(
    String endpoint,
    dynamic body, {
    bool requiresAuth = false,
  }) async {
    return await _dio.put(
      endpoint,
      data: body,
      options: _authOptions(requiresAuth),
    );
  }

  Future<Response> delete(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    dynamic body,
    bool requiresAuth = false,
  }) async {
    return await _dio.delete(
      endpoint,
      queryParameters: queryParams,
      data: body,
      options: _authOptions(requiresAuth),
    );
  }

  // Helper method to parse API standard response envelopes
  Map<String, dynamic> handleResponse(Response response) {
    final statusCode = response.statusCode;
    final data = response.data;

    if (data == null) {
      return {'success': false, 'message': 'Empty response from server'};
    }

    if (data is Map<String, dynamic>) {
      return {
        'success': data['success'] ?? (statusCode == 200 || statusCode == 201),
        'message': data['message'] ?? '',
        ...data,
      };
    }

    return {'success': false, 'message': data.toString()};
  }

  Future<_RefreshResult> _refreshTokenSynchronized({
    String? failedAuthorizationHeader,
  }) {
    final currentToken = SharedPrefs.authToken;
    if (currentToken != null &&
        currentToken.isNotEmpty &&
        failedAuthorizationHeader != null &&
        failedAuthorizationHeader != 'Bearer $currentToken') {
      // Another concurrent request already refreshed the token; retry directly.
      return Future.value(const _RefreshResult(_RefreshOutcome.refreshed));
    }

    if (_refreshFuture != null) {
      return _refreshFuture!;
    }

    final completer = Completer<_RefreshResult>();
    _refreshFuture = completer.future;

    () async {
      try {
        final token = SharedPrefs.authToken;
        final refreshToken = SharedPrefs.refreshToken;

        if (token == null ||
            token.isEmpty ||
            refreshToken == null ||
            refreshToken.isEmpty) {
          if (kDebugMode) {
            debugPrint(
              'ApiService: refresh skipped (missing local token pair)',
            );
          }
          _recordAuthDiagnostic(
            method: 'POST',
            path: ApiEndpoints.refresh,
            failureType: 'missing_local_token_pair',
            refreshOutcome: 'rejected',
            reason: 'access_or_refresh_token_missing',
          );
          completer.complete(const _RefreshResult(_RefreshOutcome.rejected));
          return;
        }

        final refreshDio =
            refreshDioForTesting ??
            Dio(
              BaseOptions(
                baseUrl: AppConstants.baseUrl,
                connectTimeout: const Duration(seconds: 30),
                receiveTimeout: const Duration(seconds: 30),
                headers: {'Content-Type': 'application/json; charset=UTF-8'},
              ),
            );
        final refreshRes = await refreshDio.post(
          ApiEndpoints.refresh,
          data: {'accessToken': token, 'refreshToken': refreshToken},
        );

        if (refreshRes.statusCode == 200 && refreshRes.data != null) {
          final data = refreshRes.data;
          final payload = data is Map ? data['data'] : null;
          if (payload is Map) {
            final newAccess = payload['accessToken'] as String?;
            final newRefresh = payload['refreshToken'] as String?;
            if (newAccess != null &&
                newAccess.isNotEmpty &&
                newRefresh != null &&
                newRefresh.isNotEmpty) {
              // The server revokes the old refresh token on rotation. Persist
              // the replacement first so an app suspension cannot leave a
              // new access token paired with the revoked refresh token.
              await SharedPrefs.setRefreshToken(newRefresh);
              await SharedPrefs.setAuthToken(newAccess);
              if (kDebugMode) {
                debugPrint('ApiService: token refresh succeeded');
              }
              completer.complete(
                const _RefreshResult(_RefreshOutcome.refreshed),
              );
              return;
            }
          }
          completer.complete(const _RefreshResult(_RefreshOutcome.rejected));
          return;
        }

        final status = refreshRes.statusCode ?? 0;
        if (status == 400 || status == 401 || status == 403) {
          _recordAuthDiagnostic(
            method: 'POST',
            path: ApiEndpoints.refresh,
            statusCode: status,
            failureType: 'http_rejected',
            refreshOutcome: 'rejected',
            reason: 'refresh_endpoint_rejected',
          );
          completer.complete(const _RefreshResult(_RefreshOutcome.rejected));
        } else {
          _recordAuthDiagnostic(
            method: 'POST',
            path: ApiEndpoints.refresh,
            statusCode: status,
            failureType: 'http_transient',
            refreshOutcome: 'transientFailure',
            reason: 'refresh_endpoint_transient_status',
          );
          completer.complete(
            _RefreshResult(
              _RefreshOutcome.transientFailure,
              DioException(
                requestOptions: refreshRes.requestOptions,
                response: refreshRes,
                type: DioExceptionType.badResponse,
              ),
            ),
          );
        }
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        final isExplicitAuthRejection =
            status == 400 || status == 401 || status == 403;
        if (kDebugMode) {
          debugPrint(
            'ApiService: refresh DioException (type=${e.type}, status=$status, rejected=$isExplicitAuthRejection)',
          );
        }
        _recordAuthDiagnostic(
          method: 'POST',
          path: ApiEndpoints.refresh,
          statusCode: status,
          failureType: e.type.name,
          refreshOutcome: isExplicitAuthRejection
              ? 'rejected'
              : 'transientFailure',
          reason: isExplicitAuthRejection
              ? 'refresh_dio_rejected'
              : 'refresh_dio_transient_error',
        );
        completer.complete(
          _RefreshResult(
            isExplicitAuthRejection
                ? _RefreshOutcome.rejected
                : _RefreshOutcome.transientFailure,
            isExplicitAuthRejection ? null : e,
          ),
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('ApiService: transient refresh exception ($e)');
        }
        _recordAuthDiagnostic(
          method: 'POST',
          path: ApiEndpoints.refresh,
          failureType: e.runtimeType.toString(),
          refreshOutcome: 'transientFailure',
          reason: 'refresh_unexpected_exception',
        );
        completer.complete(
          const _RefreshResult(_RefreshOutcome.transientFailure),
        );
      } finally {
        Future.microtask(() {
          _refreshFuture = null;
        });
      }
    }();

    return _refreshFuture!;
  }

  Future<void> _handleAuthFailure({
    String method = 'SESSION',
    String path = '',
    String reason = 'auth_rejected',
    String? expectedAuthorizationHeader,
    String? expectedRefreshToken,
  }) async {
    // A response for an older session must never clear credentials that were
    // refreshed (or replaced by a new login) while the request was in flight.
    if (expectedAuthorizationHeader != null &&
        expectedAuthorizationHeader != 'Bearer ${SharedPrefs.authToken}') {
      return;
    }
    if (expectedRefreshToken != SharedPrefs.refreshToken) return;
    if (_isLoggingOut) return;
    _isLoggingOut = true;

    _recordAuthDiagnostic(
      method: method,
      path: path,
      statusCode: 401,
      failureType: 'session_cleared',
      refreshOutcome: 'rejected',
      reason: 'navigate_to_auth:$reason',
    );

    try {
      await SharedPrefs.removeAuthToken();
      await SharedPrefs.removeRefreshToken();
      if (NavigationService.context != null) {
        NavigationService.navigateAndRemoveUntil(AppRoutes.email);
      }
      await OfflineSessionService.clearActiveUserCache();
      await SharedPrefs.removeUserData();
    } finally {
      _isLoggingOut = false;
    }
  }
}

class _AuthRefreshInterceptor extends Interceptor {
  final ApiService _api;
  final Dio _dio;

  _AuthRefreshInterceptor(this._api, this._dio);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Accept-Language'] = SharedPrefs.appLanguage;

    final requiresAuth = options.extra['requiresAuth'] == true;
    if (requiresAuth) {
      final token = SharedPrefs.authToken;
      if (token != null &&
          token.isNotEmpty &&
          !options.headers.containsKey('Authorization')) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    return handler.next(options);
  }

  @override
  Future<void> onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    if (error.response?.statusCode == 401) {
      final requiresAuth = error.requestOptions.extra['requiresAuth'] == true;
      final skipAuthRefresh =
          error.requestOptions.extra['skipAuthRefresh'] == true;
      final isRetry = error.requestOptions.extra['isRetry'] == true;
      final path = error.requestOptions.path;
      final isAuthEndpoint =
          path.contains(ApiEndpoints.login) ||
          path.contains('Login') ||
          path.contains(ApiEndpoints.verifyEmail) ||
          path.contains('verify-email') ||
          path.contains(ApiEndpoints.sendCode) ||
          path.contains('send-code') ||
          path.contains(ApiEndpoints.refresh) ||
          path.contains('api/Auth/refresh') ||
          path.contains(ApiEndpoints.forgotPassword) ||
          path.contains('forgot-password') ||
          path.contains(ApiEndpoints.verifyResetCode) ||
          path.contains('verify-reset-code') ||
          path.contains(ApiEndpoints.resetPassword) ||
          path.contains('reset-password') ||
          path.contains(ApiEndpoints.checkEmail);

      if (requiresAuth && !skipAuthRefresh && !isAuthEndpoint && !isRetry) {
        final failedAuthHeader =
            error.requestOptions.headers['Authorization'] as String?;
        final failedRefreshToken = SharedPrefs.refreshToken;
        final result = await _api._refreshTokenSynchronized(
          failedAuthorizationHeader: failedAuthHeader,
        );

        if (result.outcome == _RefreshOutcome.refreshed) {
          final newAccess = SharedPrefs.authToken;
          if (newAccess != null && newAccess.isNotEmpty) {
            try {
              final options = error.requestOptions;
              options.headers['Authorization'] = 'Bearer $newAccess';
              options.extra['isRetry'] = true;

              final clonedResponse = await _dio.fetch(options);
              return handler.resolve(clonedResponse);
            } catch (retryError) {
              if (retryError is DioException) {
                if (retryError.response?.statusCode == 401) {
                  final latestAccess = SharedPrefs.authToken;
                  if (latestAccess != null &&
                      latestAccess.isNotEmpty &&
                      latestAccess != newAccess) {
                    // Another concurrent request rotated the token again; retry once with the newer token.
                    final retryOptions = error.requestOptions;
                    retryOptions.headers['Authorization'] =
                        'Bearer $latestAccess';
                    retryOptions.extra['isRetry'] = true;
                    try {
                      final secondResponse = await _dio.fetch(retryOptions);
                      return handler.resolve(secondResponse);
                    } on DioException catch (secondError) {
                      if (secondError.response?.statusCode == 401) {
                        _api._recordAuthDiagnostic(
                          method: error.requestOptions.method,
                          path: path,
                          statusCode: 401,
                          failureType: 'protected_request_rejected',
                          refreshOutcome: 'refreshed',
                          reason: 'second_retry_401',
                        );
                      }
                      return handler.next(secondError);
                    }
                  }
                  _api._recordAuthDiagnostic(
                    method: error.requestOptions.method,
                    path: path,
                    statusCode: 401,
                    failureType: 'protected_request_rejected',
                    refreshOutcome: 'refreshed',
                    reason: 'retry_401_after_refresh',
                  );
                }
                return handler.next(retryError);
              }
              return handler.next(error);
            }
          }
        } else if (result.outcome == _RefreshOutcome.rejected) {
          // Only clear session & redirect on explicit auth rejection, never on transient network errors.
          await _api._handleAuthFailure(
            method: error.requestOptions.method,
            path: path,
            reason: 'refresh_rejected',
            expectedAuthorizationHeader: failedAuthHeader,
            expectedRefreshToken: failedRefreshToken,
          );
        } else {
          _api._recordAuthDiagnostic(
            method: error.requestOptions.method,
            path: path,
            statusCode: 401,
            failureType: 'transient_refresh_failure',
            refreshOutcome: 'transientFailure',
            reason: 'session_preserved_on_network_error',
          );
          // The protected request returned 401 because its access token
          // expired. If refresh failed temporarily, surface that failure to
          // SWR so cached data stays visible and a retry can refresh later.
          // Returning the original 401 falsely looks like a rejected session.
          if (result.error != null) {
            return handler.next(result.error!);
          }
        }
      }
    }

    return handler.next(error);
  }
}
