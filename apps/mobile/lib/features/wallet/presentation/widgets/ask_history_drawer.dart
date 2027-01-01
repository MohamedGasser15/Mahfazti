import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/ask_chat_models.dart';

/// Result returned when the user starts a fresh conversation from the drawer.
enum AskHistoryAction { newChat }

class AskHistoryDrawer extends StatefulWidget {
  const AskHistoryDrawer({super.key, required this.isAr});

  final bool isAr;

  @override
  State<AskHistoryDrawer> createState() => _AskHistoryDrawerState();
}

class _AskHistoryDrawerState extends State<AskHistoryDrawer> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      // Show locally cached conversations while the backend refresh runs.
      await AskHistoryStore.loadLocalCache();
      if (mounted) setState(() {});
      await AskHistoryStore.syncFromBackend();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(AskConversation conversation) async {
    HapticFeedback.mediumImpact();
    final isAr = widget.isAr;
    bool confirmed = false;
    if (Platform.isIOS) {
      await NeoAlertDialog.show(
        context: context,
        title: isAr ? 'حذف المحادثة؟' : 'Delete conversation?',
        message: isAr
            ? 'مش هتقدر ترجعها بعد الحذف.'
            : 'This conversation will be removed.',
        actions: [
          NeoDialogAction(
            title: isAr ? 'إلغاء' : 'Cancel',
            role: NeoDialogActionRole.cancel,
            onPressed: () {},
          ),
          NeoDialogAction(
            title: isAr ? 'حذف' : 'Delete',
            role: NeoDialogActionRole.destructive,
            onPressed: () => confirmed = true,
          ),
        ],
      );
    } else {
      confirmed =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(isAr ? 'حذف المحادثة؟' : 'Delete conversation?'),
              content: Text(
                isAr
                    ? 'مش هتقدر ترجعها بعد الحذف.'
                    : 'This conversation will be removed.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(isAr ? 'إلغاء' : 'Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(
                    isAr ? 'حذف' : 'Delete',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (confirmed && mounted) {
      AskHistoryStore.delete(conversation);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = widget.isAr;
    final bg = isDark ? const Color(0xFF1B1B1F) : const Color(0xFFF8F8FA);
    final foreground = isDark ? Colors.white : const Color(0xFF111113);
    final secondary = isDark
        ? const Color(0xFFAAAAB3)
        : const Color(0xFF777780);
    final fieldColor = isDark
        ? const Color(0xFF29292F)
        : const Color(0xFFEFEFF2);
    final separator = isDark
        ? const Color(0xFF38383F)
        : const Color(0xFFE8E8EB);
    final allItems = AskHistoryStore.items;
    final items = allItems.where((item) {
      if (_query.isEmpty) return true;
      return item.title.toLowerCase().contains(_query) ||
          (item.messages.isNotEmpty &&
              item.messages.last.text.toLowerCase().contains(_query));
    }).toList();
    final now = DateTime.now();
    final today = <AskConversation>[];
    final earlier = <AskConversation>[];
    for (final item in items) {
      final date = item.createdAt.toLocal();
      (date.year == now.year && date.month == now.month && date.day == now.day
              ? today
              : earlier)
          .add(item);
    }
    final entries = <Object>[
      if (today.isNotEmpty) ...[context.l10n.today2, ...today],
      if (earlier.isNotEmpty) ...[context.l10n.earlier, ...earlier],
    ];

    void startChat() {
      HapticFeedback.selectionClick();
      Navigator.of(context).pop(AskHistoryAction.newChat);
    }

    Widget headerButton({
      required String symbol,
      required IconData icon,
      required String label,
      required VoidCallback onPressed,
    }) {
      final fallback = IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, size: 21, color: foreground),
      );
      if (!Platform.isIOS) return fallback;
      return NeoNativeGlassButton(
        symbol: symbol,
        label: label,
        size: 44,
        brightness: isDark ? Brightness.dark : Brightness.light,
        onPressed: onPressed,
        fallback: fallback,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.horizontal(
        left: isAr ? const Radius.circular(24) : Radius.zero,
        right: isAr ? Radius.zero : const Radius.circular(24),
      ),
      child: Material(
        color: bg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            NeoOpaqueSurface(color: bg),
            Directionality(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        children: [
                          const SizedBox(height: 64),
                          if (allItems.isNotEmpty)
                            Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                20,
                                4,
                                20,
                                14,
                              ),
                              child: CupertinoSearchTextField(
                                controller: _searchController,
                                placeholder: isAr
                                    ? 'ابحث في المحادثات'
                                    : 'Search conversations',
                                backgroundColor: fieldColor,
                                borderRadius: BorderRadius.circular(12),
                                style: TextStyle(
                                  color: foreground,
                                  fontSize: 15,
                                ),
                                onChanged: (value) => setState(
                                  () => _query = value.trim().toLowerCase(),
                                ),
                              ),
                            ),
                          Expanded(
                            child:
                                entries.isEmpty &&
                                    _isLoading &&
                                    allItems.isEmpty
                                ? const Center(
                                    child: CupertinoActivityIndicator(),
                                  )
                                : entries.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        24,
                                        0,
                                        24,
                                        _query.isEmpty ? 48 : 0,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _query.isEmpty
                                                ? CupertinoIcons.chat_bubble_2
                                                : CupertinoIcons.search,
                                            color: secondary,
                                            size: _query.isEmpty ? 42 : 34,
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            _query.isEmpty
                                                ? context
                                                      .l10n
                                                      .noSavedConversationsYet
                                                : (isAr
                                                      ? 'مفيش محادثات مطابقة لبحثك'
                                                      : 'No matching conversations'),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: foreground,
                                              fontSize: _query.isEmpty
                                                  ? 19
                                                  : 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (_query.isEmpty) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              isAr
                                                  ? 'ابدأ محادثة جديدة مع محفوظ'
                                                  : 'Start a conversation with Mahfouz',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: secondary,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 18),
                                            CupertinoButton(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 18,
                                                    vertical: 9,
                                                  ),
                                              color: foreground,
                                              borderRadius:
                                                  BorderRadius.circular(22),
                                              onPressed: startChat,
                                              child: Text(
                                                isAr
                                                    ? 'محادثة جديدة'
                                                    : 'New chat',
                                                style: TextStyle(
                                                  color: bg,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior
                                            .onDrag,
                                    physics: const BouncingScrollPhysics(),
                                    padding:
                                        const EdgeInsetsDirectional.fromSTEB(
                                          20,
                                          0,
                                          20,
                                          24,
                                        ),
                                    itemCount: entries.length,
                                    itemBuilder: (context, index) {
                                      final entry = entries[index];
                                      if (entry is String) {
                                        return Padding(
                                          padding:
                                              const EdgeInsetsDirectional.fromSTEB(
                                                0,
                                                16,
                                                0,
                                                5,
                                              ),
                                          child: Text(
                                            entry,
                                            style: TextStyle(
                                              color: secondary,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        );
                                      }
                                      final item = entry as AskConversation;
                                      final preview = item.messages.isEmpty
                                          ? ''
                                          : item.messages.last.text;
                                      return Semantics(
                                        button: true,
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            Navigator.of(context).pop(item);
                                          },
                                          onLongPress: () =>
                                              _confirmDelete(item),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border(
                                                bottom: BorderSide(
                                                  color: separator,
                                                  width: 0.5,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        item.title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: foreground,
                                                          fontSize: 15.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      if (preview
                                                          .isNotEmpty) ...[
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        Text(
                                                          preview,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            color: secondary,
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Text(
                                                  DateFormat.MMMd(
                                                    isAr ? 'ar' : 'en',
                                                  ).format(
                                                    item.createdAt.toLocal(),
                                                  ),
                                                  style: TextStyle(
                                                    color: secondary,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            16,
                            8,
                            16,
                            12,
                          ),
                          child: Row(
                            children: [
                              headerButton(
                                symbol: 'xmark',
                                icon: CupertinoIcons.xmark,
                                label: isAr ? 'إغلاق' : 'Close',
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                              Expanded(
                                child: Text(
                                  isAr ? 'المحادثات' : 'Chats',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: foreground,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (allItems.isNotEmpty)
                                _NativeHistoryAction(
                                  isDark: isDark,
                                  onPressed: startChat,
                                )
                              else
                                const SizedBox(width: 44, height: 44),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Native UIKit button on iOS; a regular Flutter button is used as fallback.
class _NativeHistoryAction extends StatefulWidget {
  const _NativeHistoryAction({required this.isDark, required this.onPressed});

  final bool isDark;
  final VoidCallback onPressed;

  @override
  State<_NativeHistoryAction> createState() => _NativeHistoryActionState();
}

class _NativeHistoryActionState extends State<_NativeHistoryAction> {
  static Future<bool>? _capability;
  MethodChannel? _channel;

  static Future<bool> _checkCapability() async {
    try {
      return await const MethodChannel(
            'com.mahfazti/history_action_capability',
          ).invokeMethod<bool>('available') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final background = widget.isDark ? Colors.white : const Color(0xFF121212);
    final foreground = widget.isDark ? Colors.black : Colors.white;
    final fallback = Tooltip(
      message: 'New chat',
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        minimumSize: const Size(44, 40),
        color: background,
        borderRadius: BorderRadius.circular(20),
        onPressed: widget.onPressed,
        child: Text(
          'New chat',
          style: TextStyle(
            color: foreground,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
    if (!Platform.isIOS) return fallback;
    final painter = TextPainter(
      text: const TextSpan(
        text: 'New chat',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width + 36;
    painter.dispose();
    return FutureBuilder<bool>(
      future: _capability ??= _checkCapability(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return SizedBox(width: width, height: 40);
        }
        if (snapshot.data != true) return fallback;
        return SizedBox(
          width: width,
          height: 40,
          child: UiKitView(
            key: ValueKey('native_history_action_${widget.isDark}'),
            viewType: 'com.mahfazti/history_action',
            creationParams: {'isDark': widget.isDark, 'title': 'New chat'},
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: (id) {
              _channel?.setMethodCallHandler(null);
              final channel = MethodChannel('com.mahfazti/history_action/$id');
              _channel = channel;
              channel.setMethodCallHandler((call) async {
                if (call.method == 'onTap' && mounted) widget.onPressed();
              });
            },
          ),
        );
      },
    );
  }
}
