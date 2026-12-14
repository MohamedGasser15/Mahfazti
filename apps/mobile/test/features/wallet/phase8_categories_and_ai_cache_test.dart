import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/data/shared_data_layer.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/utils/shared_prefs.dart';
import 'package:my_wallet/features/wallet/data/repositories/category_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubHttpAdapter implements HttpClientAdapter {
  _StubHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> setActiveUser(String userId) async {
    await SharedPrefs.setAuthToken('token_$userId');
    await SharedPrefs.setCurrency('EGP');
    await SharedPrefs.setUserData(jsonEncode({'id': userId}));
  }

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (_) async => null,
    );
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.init();
    SharedDataLayer.instance = SharedDataLayer();
    CategoryRepository.cachedCategories = null;
    AskHistoryStore.clearInMemory();
    ApiService().resetTestingDio();
  });

  tearDown(() {
    ApiService().resetTestingDio();
    AskHistoryStore.clearInMemory();
    CategoryRepository.cachedCategories = null;
  });

  group('Part 1: CategoryRepository SWR & mutation invalidation', () {
    test('warm SWR emits cached data immediately then live data, isolated per user',
        () async {
      await setActiveUser('user_a');

      final dio = Dio();
      int networkCalls = 0;
      dio.httpClientAdapter = _StubHttpAdapter((options) async {
        networkCalls++;
        return ResponseBody.fromString(
          jsonEncode([
            {'id': 10, 'nameAr': 'طعام', 'nameEn': 'Food'},
            {'id': 11, 'nameAr': 'مواصلات', 'nameEn': 'Transit'},
          ]),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });
      ApiService().dioForTesting = dio;

      final repo = CategoryRepository();

      // Cold start -> fetches live and caches
      final coldStates = await repo.loadCategoriesSwr().toList();
      expect(coldStates.last.freshness, ResourceFreshness.liveFresh);
      expect(coldStates.last.data?.length, 2);
      expect(networkCalls, 1);

      // Warm start -> emits cachedFresh immediately before liveFresh
      final warmStates = await repo.loadCategoriesSwr().toList();
      expect(warmStates.first.isRefreshing, isTrue);
      expect(warmStates.length, greaterThanOrEqualTo(2));
      expect(warmStates[0].data?.length, 2);
      expect(warmStates.last.freshness, ResourceFreshness.liveFresh);
      expect(networkCalls, 2);

      // Switch to User B while offline -> User A's categories must NOT appear
      await setActiveUser('user_b');
      dio.httpClientAdapter = _StubHttpAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: const SocketException('No internet'),
        );
      });

      final userBStates = await repo.loadCategoriesSwr().toList();
      expect(userBStates.last.hasData, isFalse);
      expect(userBStates.last.isOffline, isTrue);

      // Switch back to User A offline -> User A's cached categories appear
      await setActiveUser('user_a');
      final userAOffline = await repo.loadCategoriesSwr().toList();
      expect(userAOffline.last.hasData, isTrue);
      expect(userAOffline.last.isOffline, isTrue);
      expect(userAOffline.last.data?.map((c) => c.id), [10, 11]);
    });

    test(
        'create/update/delete update categories cache with real server IDs and dirty affected scopes',
        () async {
      await setActiveUser('user_a');

      final homeScope = DataScope(userScope: 'user_a', resource: 'home');
      final summaryScope = DataScope(userScope: 'user_a', resource: 'summary');
      final budgetScope = DataScope(userScope: 'user_a', resource: 'budget');
      final txScope = DataScope(userScope: 'user_a', resource: 'transactions');
      for (final s in [homeScope, summaryScope, budgetScope, txScope]) {
        await SharedDataLayer.instance.store.write(
          s,
          CacheEnvelope(
            userScope: s.userScope,
            scopeKey: s.storageKey,
            resource: s.resource,
            updatedAt: DateTime.now().toUtc(),
            dirty: false,
            completeness: CacheCompleteness.complete,
            data: {'ok': true},
          ),
        );
      }

      final dio = Dio();
      dio.httpClientAdapter = _StubHttpAdapter((options) async {
        if (options.method == 'POST') {
          return ResponseBody.fromString(
            jsonEncode({'id': 99, 'nameAr': 'قهوة', 'nameEn': 'Coffee'}),
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        }
        if (options.method == 'PUT') {
          return ResponseBody.fromString(
            jsonEncode({'id': 99, 'nameAr': 'كافيه', 'nameEn': 'Cafe'}),
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        }
        if (options.method == 'DELETE') {
          return ResponseBody.fromString(
            '',
            204,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode([
            {'id': 10, 'nameAr': 'طعام', 'nameEn': 'Food'},
          ]),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      });
      ApiService().dioForTesting = dio;

      final repo = CategoryRepository();
      await repo.loadCategoriesSwr().last;

      // Create
      final created = await repo.createCategory('قهوة', 'Coffee');
      expect(created.id, 99);
      final afterCreate = await repo.getCachedCategories();
      expect(afterCreate?.map((c) => c.id), [10, 99]);

      for (final s in [homeScope, summaryScope, budgetScope, txScope]) {
        final env = await SharedDataLayer.instance.store.read(s);
        expect(env?.dirty, isTrue);
      }

      // Update
      final updated = await repo.updateCategory(99, 'كافيه', 'Cafe');
      expect(updated.nameEn, 'Cafe');
      final afterUpdate = await repo.getCachedCategories();
      expect(afterUpdate?.firstWhere((c) => c.id == 99).nameEn, 'Cafe');

      // Delete
      await repo.deleteCategory(99);
      final afterDelete = await repo.getCachedCategories();
      expect(afterDelete?.any((c) => c.id == 99), isFalse);
    });

    test('offline mutation fails cleanly without creating fake local IDs',
        () async {
      await setActiveUser('user_a');
      final dio = Dio();
      dio.httpClientAdapter = _StubHttpAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: const SocketException('No internet'),
        );
      });
      ApiService().dioForTesting = dio;

      final repo = CategoryRepository();
      await expectLater(
        () => repo.createCategory('اختبار', 'Test'),
        throwsException,
      );
      expect(await repo.getCachedCategories(), isNull);
    });
  });

  group('Part 2: AskHistoryStore per-user isolation & legacy safety', () {
    test(
        'isolates conversations per user with zero cross-account flash and preserves legacy key',
        () async {
      final prefs = await SharedPreferences.getInstance();
      const legacyPayload = '[{"title":"Legacy Chat","messages":[]}]';
      await prefs.setString(
        AskHistoryStore.legacySharedStorageKey,
        legacyPayload,
      );

      // User A saves an active conversation
      await setActiveUser('user_a');
      AskHistoryStore.save(
        'User A Question',
        [
          const AskMessage(text: 'User A Question', isUser: true),
          const AskMessage(text: 'User A Answer', isUser: false),
        ],
        id: 'conv_a1',
      );
      expect(AskHistoryStore.items.length, 1);
      expect(AskHistoryStore.getActiveConversation()?.id, 'conv_a1');

      // Switch to User B -> immediately empty before any async load
      await setActiveUser('user_b');
      expect(AskHistoryStore.items, isEmpty);
      expect(AskHistoryStore.getActiveConversation(), isNull);

      // Offline load for User B must NOT load User A's chat or legacy shared key
      await AskHistoryStore.loadLocalCache();
      expect(AskHistoryStore.items, isEmpty);
      expect(
        prefs.getString(AskHistoryStore.legacySharedStorageKey),
        legacyPayload,
      );

      // User B saves their own conversation
      AskHistoryStore.save(
        'User B Question',
        [const AskMessage(text: 'User B Question', isUser: true)],
        id: 'conv_b1',
      );
      expect(AskHistoryStore.items.single.id, 'conv_b1');

      // Simulate cold restart offline as User A -> User A's chat is restored
      AskHistoryStore.clearInMemory();
      await setActiveUser('user_a');
      await AskHistoryStore.loadLocalCache();
      expect(AskHistoryStore.items.single.id, 'conv_a1');
      expect(
        prefs.getString(AskHistoryStore.legacySharedStorageKey),
        legacyPayload,
      );
    });

    test('OfflineSessionService.onAuthenticated clears previous user AI history on switch',
        () async {
      await setActiveUser('user_a');
      await OfflineSessionService.onAuthenticated(explicitUserScope: 'user_a');
      AskHistoryStore.save(
        'Secret A',
        [const AskMessage(text: 'Secret A', isUser: true)],
        id: 'conv_a',
      );

      await setActiveUser('user_b');
      await OfflineSessionService.onAuthenticated(explicitUserScope: 'user_b');

      expect(AskHistoryStore.items, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(AskHistoryStore.storageKeyForUser('user_a')),
        isNull,
      );
    });

    test('rapid account switch never writes the new chat under the old user key',
        () async {
      await setActiveUser('user_a');
      AskHistoryStore.save(
        'Secret A',
        [const AskMessage(text: 'Secret A', isUser: true)],
        id: 'conv_a',
      );

      // setUserData changes the in-memory user before its secure write awaits.
      final switchUser = SharedPrefs.setUserData(jsonEncode({'id': 'user_b'}));
      AskHistoryStore.save(
        'Secret B',
        [const AskMessage(text: 'Secret B', isUser: true)],
        id: 'conv_b',
      );
      await switchUser;
      AskHistoryStore.clearInMemory();
      await AskHistoryStore.loadLocalCache(expectedUserScope: 'user_b');
      expect(AskHistoryStore.items.single.id, 'conv_b');

      final prefs = await SharedPreferences.getInstance();
      final savedA = prefs.getString(AskHistoryStore.storageKeyForUser('user_a'));
      final savedB = prefs.getString(AskHistoryStore.storageKeyForUser('user_b'));
      expect(savedA, contains('Secret A'));
      expect(savedA, isNot(contains('Secret B')));
      expect(savedB, contains('Secret B'));
      expect(savedB, isNot(contains('Secret A')));
    });
  });
}
