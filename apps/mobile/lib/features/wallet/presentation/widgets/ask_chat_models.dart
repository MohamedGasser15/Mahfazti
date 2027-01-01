import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_wallet/core/constants/app_constants.dart';
import 'package:my_wallet/core/data/data_scope.dart';
import 'package:my_wallet/core/services/api_service.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/features/wallet/data/repositories/ai_financial_repository.dart';

/// A single chat message.
class AskMessage {
  final String text;
  final bool isUser;
  final bool isWelcome;

  const AskMessage({
    required this.text,
    required this.isUser,
    this.isWelcome = false,
  });

  Map<String, dynamic> toJson() => {
    'text': text,
    'isUser': isUser,
    if (isWelcome) 'isWelcome': true,
  };

  factory AskMessage.fromJson(Map<String, dynamic> json) => AskMessage(
    text: json['text']?.toString() ?? '',
    isUser: json['isUser'] == true,
    isWelcome: json['isWelcome'] == true,
  );
}

/// One saved conversation.
class AskConversation {
  final String? id;
  final String title;
  final List<AskMessage> messages;
  final DateTime createdAt;

  AskConversation({
    this.id,
    required this.title,
    required this.messages,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'title': title,
    'messages': messages.map((m) => m.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
  };

  factory AskConversation.fromJson(Map<String, dynamic> json) =>
      AskConversation(
        id: json['id']?.toString(),
        title: json['title']?.toString() ?? '',
        messages: (json['messages'] as List? ?? [])
            .map((m) => AskMessage.fromJson(m as Map<String, dynamic>))
            .toList(),
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'])
            : DateTime.now(),
      );
}

/// Chat history manager connected to AI repository with user-isolated local
/// persistence.
class AskHistoryStore {
  AskHistoryStore._();

  static final List<AskConversation> _items = <AskConversation>[];
  static final AiFinancialRepository _aiRepo = AiFinancialRepository();

  /// Legacy shared key from before per-user isolation. Never attributed to any
  /// user without ownership proof and never silently deleted.
  static const String legacySharedStorageKey = 'ask_history_conversations_v2';
  static const String _scopedKeyPrefix = 'ask_history_conversations_v3_';

  static String? _loadedUserScope;
  static Future<void> _pendingWrite = Future<void>.value();

  static String get currentUserScope => DataScope.sanitizeSegment(
    WalletCacheService.resolveCurrentUserScope(),
    fallback: 'guest',
  );

  static String storageKeyForUser(String userScope) =>
      '$_scopedKeyPrefix${DataScope.sanitizeSegment(userScope, fallback: 'guest')}';

  static void _ensureScopeOrClear() {
    final activeScope = currentUserScope;
    if (_loadedUserScope != null && _loadedUserScope != activeScope) {
      _items.clear();
      _loadedUserScope = null;
    }
  }

  /// Returns conversations belonging strictly to the active user scope.
  /// Returns an empty list immediately if the active user changed and the new
  /// user's cache has not yet been loaded.
  static List<AskConversation> get items {
    _ensureScopeOrClear();
    if (_loadedUserScope != currentUserScope) {
      return <AskConversation>[];
    }
    return _items;
  }

  /// Clears only the in-memory list (preserving persisted per-user storage).
  static void clearInMemory() {
    _items.clear();
    _loadedUserScope = null;
  }

  /// Clears persisted and in-memory conversations for [userScope].
  static Future<void> clearForUser(String userScope) async {
    final normalized = DataScope.sanitizeSegment(userScope, fallback: 'guest');
    if (_loadedUserScope == normalized) {
      _items.clear();
      _loadedUserScope = null;
    }
    try {
      await _pendingWrite;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKeyForUser(normalized));
    } catch (_) {}
  }

  /// Checks whether the legacy un-scoped key still exists on disk without
  /// attributing or deleting it.
  static Future<bool> hasUnclaimedLegacyHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(legacySharedStorageKey);
      return raw != null && raw.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<void> loadLocalCache({String? expectedUserScope}) async {
    final targetScope = DataScope.sanitizeSegment(
      expectedUserScope ?? currentUserScope,
      fallback: 'guest',
    );
    if (_loadedUserScope == targetScope) return;

    _items.clear();
    _loadedUserScope = null;

    try {
      await _pendingWrite;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKeyForUser(targetScope));
      // Guard against user switch while awaiting SharedPreferences.
      if (targetScope != currentUserScope) {
        return;
      }
      if (raw != null && raw.isNotEmpty) {
        final List list = jsonDecode(raw);
        for (final item in list) {
          final conv = AskConversation.fromJson(item as Map<String, dynamic>);
          if (!_items.any(
            (c) => (c.id != null && c.id == conv.id) || c.title == conv.title,
          )) {
            _items.add(conv);
          }
        }
      }
      _loadedUserScope = targetScope;
    } catch (_) {}
  }

  static Future<void> _persist(String targetScope) {
    if (targetScope != currentUserScope) return Future<void>.value();
    // Capture the owner's conversations before the first await. A user switch
    // can clear or replace _items while SharedPreferences is opening.
    final payload = jsonEncode(_items.map((c) => c.toJson()).toList());
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(storageKeyForUser(targetScope), payload);
      } catch (_) {}
    });
    return _pendingWrite;
  }

  static void save(
    String title,
    List<AskMessage> messages, {
    String? id,
    String? userScope,
  }) {
    if (messages.isEmpty) return;
    final targetScope = DataScope.sanitizeSegment(
      userScope ?? currentUserScope,
      fallback: 'guest',
    );
    if (targetScope != currentUserScope) return;
    _ensureScopeOrClear();
    _loadedUserScope ??= targetScope;

    int existingIdx = -1;
    if (id != null) {
      existingIdx = _items.indexWhere((c) => c.id != null && c.id == id);
    }
    if (existingIdx < 0 && _items.isNotEmpty) {
      if (_items.first.id == null || _items.first.title == title) {
        existingIdx = 0;
      }
    }

    final conv = AskConversation(
      id: id ?? (existingIdx >= 0 ? _items[existingIdx].id : null),
      title: title,
      messages: List<AskMessage>.from(messages),
      createdAt: existingIdx >= 0
          ? _items[existingIdx].createdAt
          : DateTime.now(),
    );

    if (existingIdx >= 0) {
      _items[existingIdx] = conv;
    } else {
      _items.insert(0, conv);
    }
    _persist(targetScope);
  }

  static AskConversation? getActiveConversation() {
    final scopedItems = items;
    if (scopedItems.isNotEmpty && scopedItems.first.messages.isNotEmpty) {
      return scopedItems.first;
    }
    return null;
  }

  static String? getActiveConversationId() {
    final scopedItems = items;
    if (scopedItems.isNotEmpty) {
      return scopedItems.first.id;
    }
    return null;
  }

  static Future<void> syncFromBackend() async {
    final targetScope = currentUserScope;
    await loadLocalCache(expectedUserScope: targetScope);
    if (targetScope != currentUserScope) return;
    if (AppConstants.isTestingEnvironment && !ApiService().hasTestingDio) {
      return;
    }

    try {
      final remoteList = await _aiRepo.getConversations();
      if (targetScope != currentUserScope) return;
      if (remoteList.isNotEmpty) {
        for (final r in remoteList) {
          final idx = _items.indexWhere((c) => c.id == r.id);
          if (idx < 0) {
            _items.add(
              AskConversation(
                id: r.id,
                title: r.title,
                messages:
                    r.lastMessageSnippet != null &&
                        r.lastMessageSnippet!.isNotEmpty
                    ? [AskMessage(text: r.lastMessageSnippet!, isUser: false)]
                    : [],
                createdAt: r.createdAt,
              ),
            );
          }
        }
        await _persist(targetScope);
      }
    } catch (_) {}
  }

  static void delete(AskConversation conversation) {
    final targetScope = currentUserScope;
    _ensureScopeOrClear();
    _items.remove(conversation);
    _persist(targetScope);
    if (conversation.id != null &&
        (!AppConstants.isTestingEnvironment || ApiService().hasTestingDio)) {
      _aiRepo.deleteConversation(conversation.id!);
    }
  }
}
