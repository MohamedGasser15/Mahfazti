import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:my_wallet/core/data/offline_session_service.dart';
import 'package:my_wallet/core/data/request_coordinator.dart';
import 'package:my_wallet/core/data/resource_state.dart';
import 'package:my_wallet/core/services/wallet_cache_service.dart';
import 'package:my_wallet/core/services/wallet_data_sync_service.dart';
import 'package:my_wallet/core/utils/money_formatter.dart';
import 'package:my_wallet/features/wallet/data/models/savings_goal_models.dart';
import 'package:my_wallet/features/wallet/data/repositories/savings_goal_repository.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/savings_goal_details_modal.dart';
import 'package:neo_cupertino/neo_cupertino.dart';
import 'package:my_wallet/core/extensions/context_extensions.dart';

class GoalsOverviewSheet {
  static Future<void> show(
    BuildContext context, {
    required List<AccountItem> availableAccounts,
    List<SavingsGoalModel>? initialGoals,
    SavingsGoalRepository? savingsGoalRepository,
    VoidCallback? onCreateGoal,
    VoidCallback? onUpdated,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final parentDirection = Directionality.of(context);
    Widget buildBody() => _GoalsOverviewContent(
      availableAccounts: availableAccounts,
      initialGoals: initialGoals,
      savingsGoalRepository: savingsGoalRepository,
      onCreateGoal: onCreateGoal,
      onUpdated: onUpdated,
    );

    if (Platform.isIOS) {
      return GlassModalSheet.show<void>(
        context: context,
        useRootNavigator: true,
        platformViewBackdrop: false,
        halfSize: 0.68,
        fullSize: 0.90,
        initialState: GlassSheetState.full,
        topBorderRadius: 38,
        fullTopBorderRadius: 38,
        bottomMargin: 0,
        bottomBorderRadius: 0,
        fullBottomBorderRadius: 0,
        showDragIndicator: true,
        dragIndicatorColor: isDark
            ? Colors.white.withValues(alpha: 0.35)
            : const Color(0x33000000),
        barrierColor:
            isDark ? const Color(0x80000000) : const Color(0x33000000),
        interactionScale: 1.0,
        stretch: 0,
        enableInteractionGlow: false,
        enableSaturationGlow: false,
        fillThreshold: 1.0,
        expandedColor: const Color(0xFFF7F8F8),
        expandedDarkColor: const Color(0xFF16161A),
        quality: GlassQuality.minimal,
        settings: LiquidGlassSettings(
          thickness: 0,
          blur: 0,
          glassColor:
              isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8),
          chromaticAberration: 0,
          lightIntensity: 0,
          ambientStrength: 0,
          fresnelStrength: 0,
          refractiveIndex: 1,
          saturation: 1,
          glowIntensity: 0,
          shadowElevation: 0,
          whitenStrength: 0,
          bodyMode: GlassBodyMode.clear,
        ),
        builder: (sheetCtx) => Directionality(
          textDirection: parentDirection,
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle(
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodyMedium!
                  .copyWith(decoration: TextDecoration.none),
              child: buildBody(),
            ),
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: parentDirection,
        child: buildBody(),
      ),
    );
  }
}

class _GoalsOverviewContent extends StatefulWidget {
  final List<AccountItem> availableAccounts;
  final List<SavingsGoalModel>? initialGoals;
  final SavingsGoalRepository? savingsGoalRepository;
  final VoidCallback? onCreateGoal;
  final VoidCallback? onUpdated;

  const _GoalsOverviewContent({
    required this.availableAccounts,
    this.initialGoals,
    this.savingsGoalRepository,
    this.onCreateGoal,
    this.onUpdated,
  });

  @override
  State<_GoalsOverviewContent> createState() => _GoalsOverviewContentState();
}

class _GoalsOverviewContentState extends State<_GoalsOverviewContent> {
  late final SavingsGoalRepository _repo;
  List<SavingsGoalModel> _goals = const [];
  bool _loading = true;
  bool _isOffline = false;
  DateTime? _lastUpdatedAt;
  String? _error;
  int _reqSeq = 0;
  String _activeUserScope = 'guest';
  StreamSubscription<void>? _syncSub;
  StreamSubscription<ResourceState<List<SavingsGoalModel>>>? _goalsSub;

  @override
  void initState() {
    super.initState();
    _activeUserScope = WalletCacheService.resolveCurrentUserScope();
    _repo = widget.savingsGoalRepository ?? SavingsGoalRepository();
    if (widget.initialGoals != null) {
      _goals = widget.initialGoals!;
      _loading = false;
    } else {
      _load();
    }
    _syncSub = WalletDataSyncService.onDataChanged.listen((_) {
      if (mounted) _load(forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _syncSub?.cancel();
    _goalsSub?.cancel();
    super.dispose();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final userScope = WalletCacheService.resolveCurrentUserScope();
    if (userScope != _activeUserScope) {
      _activeUserScope = userScope;
      _goals = const [];
      _isOffline = false;
      _lastUpdatedAt = null;
    }
    final seq = ++_reqSeq;
    if (mounted) {
      setState(() {
        _loading = _goals.isEmpty;
        _error = null;
      });
    }
    await _goalsSub?.cancel();
    if (!mounted) return;

    final completer = Completer<void>();
    _goalsSub = _repo
        .loadGoalsSwr(
          priority: RequestPriority.high,
          forceRefresh: forceRefresh,
        )
        .listen(
          (state) {
            if (!mounted ||
                seq != _reqSeq ||
                userScope != WalletCacheService.resolveCurrentUserScope()) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            if (state.data != null) {
              setState(() {
                _goals = state.data!;
                _loading = false;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
                _error = null;
              });
            } else if (!state.isRefreshing) {
              setState(() {
                _loading = false;
                _isOffline = state.isOffline;
                _lastUpdatedAt = state.updatedAt;
                if (_goals.isEmpty) {
                  _error = (state.error?.toString() ?? 'Failed to load goals')
                      .replaceFirst('Exception: ', '');
                }
              });
            }
            if (!state.isRefreshing && !completer.isCompleted) {
              completer.complete();
            }
          },
          onError: (Object e) {
            if (!mounted || seq != _reqSeq) {
              if (!completer.isCompleted) completer.complete();
              return;
            }
            setState(() {
              _loading = false;
              if (_goals.isEmpty) {
                _error = e.toString().replaceFirst('Exception: ', '');
              }
            });
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
        );
    return completer.future;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final isIOS = Platform.isIOS;
    final scrollProvider = ScrollControllerProvider.of(context);
    final sheetBg = isDark ? const Color(0xFF16161A) : const Color(0xFFF7F8F8);
    final cardBg = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE5E7EB);
    final mutedColor = isDark ? Colors.grey[400]! : const Color(0xFF8E8E93);

    // Group goals by currency so multi-currency goals are never silently omitted or mixed.
    final goalsByCurrency = <String, List<SavingsGoalModel>>{};
    for (final g in _goals) {
      final curr = g.currency.trim().isEmpty
          ? 'EGP'
          : g.currency.trim().toUpperCase();
      goalsByCurrency.putIfAbsent(curr, () => []).add(g);
    }
    final currencyEntries = goalsByCurrency.entries.toList();

    final scrollContent = SingleChildScrollView(
      controller: scrollProvider?.controller,
      physics: scrollProvider?.physics ?? const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        20,
        isIOS ? 20 : 16,
        20,
        28 + (isIOS ? MediaQuery.paddingOf(context).bottom : 0),
      ),
      child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFA16207).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.flag_rounded,
                      color: isDark
                          ? const Color(0xFFFCD34D)
                          : const Color(0xFFA16207),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.l10n.goalsTitle,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  if (isIOS)
                    const SizedBox(width: 52)
                  else
                    IconButton(
                      key: const ValueKey('goals_overview_close_btn'),
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: (isDark ? Colors.white : Colors.black)
                            .withValues(alpha: 0.06),
                        minimumSize: const Size(34, 34),
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                ],
              ),
              if (_isOffline && _goals.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  key: const ValueKey('goals_offline_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: isDark ? 0.14 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    OfflineSessionService.formatOfflineBanner(
                      isAr: isAr,
                      lastUpdatedAt: _lastUpdatedAt,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? Colors.amber.shade200
                          : Colors.amber.shade900,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                key: const ValueKey('goals_overview_summary_card'),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (currencyEntries.isEmpty) ...[
                      Text(
                        context.l10n.totalSaved,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '0 EGP',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ] else
                      for (int i = 0; i < currencyEntries.length; i++) ...[
                        if (i > 0) ...[
                          const SizedBox(height: 14),
                          Divider(
                            height: isIOS ? 0.5 : 1,
                            thickness: isIOS ? 0.5 : null,
                            color: isIOS
                                ? (isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.08))
                                : borderColor,
                          ),
                          const SizedBox(height: 14),
                        ],
                        Builder(
                          builder: (context) {
                            final entry = currencyEntries[i];
                            final curr = entry.key;
                            final list = entry.value;
                            final directCash = list.fold<double>(
                              0.0,
                              (sum, g) => sum + g.totalContributedAmount,
                            );
                            final assetBacked = list.fold<double>(
                              0.0,
                              (sum, g) =>
                                  sum +
                                  g.linkedCertificatesBalance +
                                  g.linkedGoldBalance,
                            );
                            final totalSaved = directCash + assetBacked;
                            final target = list.fold<double>(
                              0.0,
                              (sum, g) => sum + g.targetAmount,
                            );
                            final ratio = target > 0
                                ? (totalSaved / target).clamp(0.0, 1.0)
                                : 0.0;
                            final pct = target > 0
                                ? ((totalSaved / target) * 100)
                                      .clamp(0, 999)
                                      .round()
                                : 0;
                            return Container(
                              key: ValueKey('goals_summary_currency_$curr'),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    currencyEntries.length > 1
                                        ? (isAr
                                              ? 'إجمالي المدخر ($curr)'
                                              : 'Total saved ($curr)')
                                        : (context.l10n.totalSaved),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: mutedColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${MoneyFormatter.format(totalSaved)} $curr',
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                  if (target > 0) ...[
                                    const SizedBox(height: 10),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 6,
                                        backgroundColor: isDark
                                            ? Colors.white12
                                            : const Color(0xFFE5E7EB),
                                        valueColor: AlwaysStoppedAnimation(
                                          ratio >= 1.0
                                              ? const Color(0xFF10B981)
                                              : (isDark
                                                    ? const Color(0xFFFCD34D)
                                                    : const Color(0xFFA16207)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      isAr
                                          ? '$pct% من ${MoneyFormatter.format(target)} $curr'
                                          : '$pct% of ${MoneyFormatter.format(target)} $curr',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: mutedColor,
                                      ),
                                    ),
                                  ],
                                  if (assetBacked > 0) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      isAr
                                          ? 'يشمل ${MoneyFormatter.format(assetBacked)} $curr تغطية ذهب وشهادات'
                                          : 'Includes ${MoneyFormatter.format(assetBacked)} $curr from linked assets',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF10B981),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                context.l10n.yourGoals,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (_error != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFEF4444)),
                  ),
                )
              else if (_goals.isEmpty)
                Container(
                  key: const ValueKey('goals_overview_empty_state'),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.savings_outlined,
                        size: 36,
                        color: mutedColor,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.noSavingsGoalsYetStartYour,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: mutedColor),
                      ),
                    ],
                  ),
                )
              else
                ..._goals.map((g) {
                  final status = g.evaluateStatus();
                  final (statusLabel, statusColor) = switch (status) {
                    SavingsGoalStatus.completed => (
                      context.l10n.completed,
                      const Color(0xFF10B981),
                    ),
                    SavingsGoalStatus.overdue => (
                      context.l10n.overdue4,
                      const Color(0xFFEF4444),
                    ),
                    SavingsGoalStatus.behind => (
                      context.l10n.behind,
                      const Color(0xFFD97706),
                    ),
                    SavingsGoalStatus.onTrack => (
                      context.l10n.onTrack,
                      const Color(0xFF2563EB),
                    ),
                  };
                  final pct = g.targetAmount > 0
                      ? (g.totalProgressAmount / g.targetAmount).clamp(0.0, 1.0)
                      : 0.0;
                  final backed = g.linkedCertificatesBalance + g.linkedGoldBalance;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      key: ValueKey('goals_overview_item_${g.id}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        await SavingsGoalDetailsModal.show(
                          context,
                          goalAccount: g.toGoalAccountItem(),
                          availableAccounts: widget.availableAccounts,
                          onUpdated: () {
                            _load();
                            widget.onUpdated?.call();
                          },
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    g.name,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              g.targetAmount > 0
                                  ? '${MoneyFormatter.format(g.totalProgressAmount)} / ${MoneyFormatter.format(g.targetAmount)} ${g.currency}'
                                  : '${MoneyFormatter.format(g.totalProgressAmount)} ${g.currency}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                            if (g.targetAmount > 0) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: pct,
                                  minHeight: 6,
                                  backgroundColor:
                                      isDark ? Colors.white12 : Colors.black12,
                                  valueColor: const AlwaysStoppedAnimation(
                                    Color(0xFF10B981),
                                  ),
                                ),
                              ),
                            ],
                            if (backed > 0) ...[
                              const SizedBox(height: 6),
                              Text(
                                isAr
                                    ? 'نقدي: ${MoneyFormatter.format(g.totalContributedAmount)} · تغطية أصول: ${MoneyFormatter.format(backed)} ${g.currency}'
                                    : 'Direct cash: ${MoneyFormatter.format(g.totalContributedAmount)} · Asset-backed: ${MoneyFormatter.format(backed)} ${g.currency}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: mutedColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              if (widget.onCreateGoal != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: const ValueKey('goals_overview_create_btn'),
                    onPressed: () {
                      if (_isOffline) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              OfflineSessionService.formatOfflineMutationError(
                                isAr,
                              ),
                            ),
                          ),
                        );
                        return;
                      }
                      Navigator.of(context).pop();
                      widget.onCreateGoal!();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: cardBg,
                      side: BorderSide(color: borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      context.l10n.createGoal,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );

    if (isIOS) {
      return MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: Container(
          color: sheetBg,
          child: Stack(
            children: [
              scrollContent,
              PositionedDirectional(
                top: 12,
                end: 16,
                child: GlassButton(
                  key: const ValueKey('goals_overview_close_btn'),
                  width: 44,
                  height: 44,
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: isDark
                      ? LiquidGlassSettings.ios27Dark
                      : LiquidGlassSettings.ios27Light,
                  onTap: () => Navigator.of(context).pop(),
                  icon: Icon(
                    CupertinoIcons.xmark,
                    size: 20,
                    color: isDark ? Colors.white : const Color(0xFF09090B),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SafeArea(top: false, child: scrollContent),
    );
  }
}
