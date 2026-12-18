import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/constants/api_constants.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) onFetch;

  _MockAdapter(this.onFetch);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => onFetch(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> data, int statusCode) {
  return ResponseBody.fromBytes(
    utf8.encode(jsonEncode(data)),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final secureStore = <String, String>{};

  setUpAll(() {
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map?;
          final key = args?['key']?.toString();
          switch (call.method) {
            case 'read':
              return key != null ? secureStore[key] : null;
            case 'write':
              if (key != null && args?['value'] != null) {
                secureStore[key] = args!['value'].toString();
              }
              return null;
            case 'delete':
              if (key != null) secureStore.remove(key);
              return null;
            case 'deleteAll':
              secureStore.clear();
              return null;
            default:
              return null;
          }
        });
  });

  setUp(() async {
    secureStore.clear();
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    await SharedPrefs.setAuthToken('expired-access');
    await SharedPrefs.setRefreshToken('valid-refresh');
    ApiService().resetAuthStateForTesting();
  });

  test(
    'Concurrent 401s trigger a single refresh and retry all requests',
    () async {
      int refreshCalls = 0;
      int apiCalls = 0;

      final refreshDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      refreshDio.httpClientAdapter = _MockAdapter((options) async {
        if (options.path.contains(ApiEndpoints.refresh)) {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return _jsonBody({
            'success': true,
            'data': {
              'accessToken': 'fresh-access',
              'refreshToken': 'fresh-refresh',
            },
          }, 200);
        }
        return _jsonBody({}, 404);
      });

      final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      mainDio.httpClientAdapter = _MockAdapter((options) async {
        apiCalls++;
        final auth = options.headers['Authorization'];
        if (auth == 'Bearer expired-access') {
          return _jsonBody({'message': 'Unauthorized'}, 401);
        }
        if (auth == 'Bearer fresh-access') {
          return _jsonBody({'ok': true, 'path': options.path}, 200);
        }
        return _jsonBody({'message': 'Bad token'}, 401);
      });

      final api = ApiService();
      api.refreshDioForTesting = refreshDio;
      api.dioForTesting = mainDio;

      final results = await Future.wait([
        api.get('/api/Wallet/home', requiresAuth: true),
        api.get('/api/Budget', requiresAuth: true),
        api.get('/api/Account', requiresAuth: true),
      ]);

      expect(refreshCalls, 1);
      expect(apiCalls, 6); // 3 initial 401s + 3 retried 200s
      expect(results.every((r) => r.statusCode == 200), isTrue);
      expect(SharedPrefs.authToken, 'fresh-access');
      expect(SharedPrefs.refreshToken, 'fresh-refresh');
    },
  );

  test(
    'Transient network error during refresh keeps tokens intact and does not log out',
    () async {
      final refreshDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      refreshDio.httpClientAdapter = _MockAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
          message: 'Timeout',
        );
      });

      final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      mainDio.httpClientAdapter = _MockAdapter((options) async {
        return _jsonBody({'message': 'Unauthorized'}, 401);
      });

      final api = ApiService();
      api.refreshDioForTesting = refreshDio;
      api.dioForTesting = mainDio;

      await expectLater(
        () => api.get('/api/Wallet/home', requiresAuth: true),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.connectionTimeout,
          ),
        ),
      );

      expect(SharedPrefs.authToken, 'expired-access');
      expect(SharedPrefs.refreshToken, 'valid-refresh');
    },
  );

  test(
    'Refresh server failure reports 503 instead of expired access 401',
    () async {
      final refreshDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      refreshDio.httpClientAdapter = _MockAdapter((options) async {
        return _jsonBody({'message': 'Temporarily unavailable'}, 503);
      });

      final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      mainDio.httpClientAdapter = _MockAdapter((options) async {
        return _jsonBody({'message': 'Unauthorized'}, 401);
      });

      final api = ApiService();
      api.refreshDioForTesting = refreshDio;
      api.dioForTesting = mainDio;

      await expectLater(
        () => api.get('/api/Wallet/home', requiresAuth: true),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'refresh status',
            503,
          ),
        ),
      );
      expect(SharedPrefs.authToken, 'expired-access');
      expect(SharedPrefs.refreshToken, 'valid-refresh');
    },
  );

  test('Explicit 401 rejection on refresh clears tokens and session', () async {
    final refreshDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
    refreshDio.httpClientAdapter = _MockAdapter((options) async {
      return _jsonBody({'message': 'Refresh token expired'}, 401);
    });

    final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
    mainDio.httpClientAdapter = _MockAdapter((options) async {
      return _jsonBody({'message': 'Unauthorized'}, 401);
    });

    final api = ApiService();
    api.refreshDioForTesting = refreshDio;
    api.dioForTesting = mainDio;

    await expectLater(
      () => api.get('/api/Wallet/home', requiresAuth: true),
      throwsA(isA<DioException>()),
    );

    expect(SharedPrefs.authToken, isNull);
    expect(SharedPrefs.refreshToken, isNull);
  });

  test('Late refresh rejection cannot log out a newer session', () async {
    final refreshDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
    refreshDio.httpClientAdapter = _MockAdapter((options) async {
      await SharedPrefs.setRefreshToken('new-session-refresh');
      await SharedPrefs.setAuthToken('new-session-access');
      return _jsonBody({'message': 'Old refresh rejected'}, 401);
    });

    final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
    mainDio.httpClientAdapter = _MockAdapter((options) async {
      return _jsonBody({'message': 'Unauthorized'}, 401);
    });

    final api = ApiService();
    api.refreshDioForTesting = refreshDio;
    api.dioForTesting = mainDio;

    await expectLater(
      () => api.get('/api/Wallet/home', requiresAuth: true),
      throwsA(isA<DioException>()),
    );

    expect(SharedPrefs.authToken, 'new-session-access');
    expect(SharedPrefs.refreshToken, 'new-session-refresh');
  });

  test('401 from protected request after successful refresh keeps session', () async {
    final refreshDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
    refreshDio.httpClientAdapter = _MockAdapter((options) async {
      return _jsonBody({
        'success': true,
        'data': {
          'accessToken': 'fresh-access',
          'refreshToken': 'fresh-refresh',
        },
      }, 200);
    });

    final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
    mainDio.httpClientAdapter = _MockAdapter((options) async {
      return _jsonBody({'message': 'Unauthorized'}, 401);
    });

    final api = ApiService();
    api.refreshDioForTesting = refreshDio;
    api.dioForTesting = mainDio;

    await expectLater(
      () => api.get('/api/Wallet/home', requiresAuth: true),
      throwsA(isA<DioException>()),
    );

    expect(SharedPrefs.authToken, 'fresh-access');
    expect(SharedPrefs.refreshToken, 'fresh-refresh');
    expect(
      api.recentAuthDiagnostics.any(
        (event) => event.reason == 'retry_401_after_refresh',
      ),
      isTrue,
    );
  });

  test(
    'Missing refresh token logs redacted diagnostic without leaking secrets and clears session',
    () async {
      await SharedPrefs.removeRefreshToken();

      final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      mainDio.httpClientAdapter = _MockAdapter((options) async {
        return _jsonBody({'message': 'Unauthorized'}, 401);
      });

      final api = ApiService();
      api.dioForTesting = mainDio;

      await expectLater(
        () => api.get('/api/Wallet/home', requiresAuth: true),
        throwsA(isA<DioException>()),
      );

      expect(SharedPrefs.authToken, isNull);
      final events = api.recentAuthDiagnostics;
      expect(events, isNotEmpty);
      expect(
        events.any((e) => e.failureType == 'missing_local_token_pair'),
        isTrue,
      );
      expect(
        events.any((e) => e.reason == 'navigate_to_auth:refresh_rejected'),
        isTrue,
      );
      expect(
        events.every((e) => !e.toString().contains('expired-access')),
        isTrue,
      );
    },
  );

  test(
    'Retry 401 recovers if another concurrent request already rotated token',
    () async {
      final mainDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      int callCount = 0;
      mainDio.httpClientAdapter = _MockAdapter((options) async {
        callCount++;
        final auth = options.headers['Authorization'] as String?;
        if (auth == 'Bearer expired-access') {
          return _jsonBody({'message': 'Unauthorized'}, 401);
        }
        if (auth == 'Bearer fresh-access') {
          // Simulate another request rotating token before this retry reached server
          await SharedPrefs.setAuthToken('newer-access');
          return _jsonBody({'message': 'Stale'}, 401);
        }
        if (auth == 'Bearer newer-access') {
          return _jsonBody({'ok': true}, 200);
        }
        return _jsonBody({'message': 'Unexpected'}, 500);
      });

      final refreshDio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      refreshDio.httpClientAdapter = _MockAdapter((options) async {
        return _jsonBody({
          'success': true,
          'data': {
            'accessToken': 'fresh-access',
            'refreshToken': 'fresh-refresh',
          },
        }, 200);
      });

      final api = ApiService();
      api.refreshDioForTesting = refreshDio;
      api.dioForTesting = mainDio;

      final response = await api.get('/api/Wallet/home', requiresAuth: true);
      expect(response.statusCode, 200);
      expect(callCount, 3);
      expect(SharedPrefs.authToken, 'newer-access');
    },
  );
}
