import 'package:flutter/material.dart';
import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

enum SavingsGoalStatus { onTrack, behind, completed, overdue }

class SavingsGoalTransactionModel {
  final int id;
  final int savingsGoalId;
  final String type; // top_up | withdraw | spend | external_initial | legacy_in | legacy_out
  final String sourceKind; // goal_ledger | legacy_account
  final bool isReversible;
  final double amount;
  final String currency;
  final int? sourceAccountId;
  final String? sourceAccountName;
  final double? sourceAmount;
  final String? sourceCurrency;
  final double exchangeRate;
  final int? categoryId;
  final String? categoryNameAr;
  final String? categoryNameEn;
  final int? walletTransactionId;
  final DateTime date;
  final String? note;
  final DateTime createdAt;

  const SavingsGoalTransactionModel({
    required this.id,
    required this.savingsGoalId,
    required this.type,
    this.sourceKind = 'goal_ledger',
    this.isReversible = true,
    required this.amount,
    required this.currency,
    this.sourceAccountId,
    this.sourceAccountName,
    this.sourceAmount,
    this.sourceCurrency,
    this.exchangeRate = 1.0,
    this.categoryId,
    this.categoryNameAr,
    this.categoryNameEn,
    this.walletTransactionId,
    required this.date,
    this.note,
    required this.createdAt,
  });

  factory SavingsGoalTransactionModel.fromJson(Map<String, dynamic> json) {
    final sourceKind = json['sourceKind']?.toString() ?? 'goal_ledger';
    return SavingsGoalTransactionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      savingsGoalId: (json['savingsGoalId'] as num?)?.toInt() ?? 0,
      type: json['type']?.toString() ?? 'top_up',
      sourceKind: sourceKind,
      isReversible:
          (json['isReversible'] as bool?) ?? (sourceKind == 'goal_ledger'),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString() ?? 'EGP',
      sourceAccountId: (json['sourceAccountId'] as num?)?.toInt(),
      sourceAccountName: json['sourceAccountName']?.toString(),
      sourceAmount: (json['sourceAmount'] as num?)?.toDouble(),
      sourceCurrency: json['sourceCurrency']?.toString(),
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      categoryId: (json['categoryId'] as num?)?.toInt(),
      categoryNameAr: json['categoryNameAr']?.toString(),
      categoryNameEn: json['categoryNameEn']?.toString(),
      walletTransactionId: (json['walletTransactionId'] as num?)?.toInt(),
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      note: json['note']?.toString(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class SavingsGoalModel {
  final int id;
  final String name;
  final String currency;
  final double targetAmount;
  final double contributedAmount;
  final double legacyAccountBalance;
  final double totalContributedAmount;
  final double linkedCertificatesBalance;
  final double linkedGoldBalance;
  final double totalProgressAmount;
  final int? legacySavingsAccountId;
  final DateTime? targetDate;
  final DateTime? createdAt;
  final List<GoalLinkedCertificateItem> linkedCertificates;
  final List<GoalLinkedGoldItem> linkedGoldAccounts;

  const SavingsGoalModel({
    required this.id,
    required this.name,
    required this.currency,
    required this.targetAmount,
    this.contributedAmount = 0.0,
    this.legacyAccountBalance = 0.0,
    this.totalContributedAmount = 0.0,
    this.linkedCertificatesBalance = 0.0,
    this.linkedGoldBalance = 0.0,
    this.totalProgressAmount = 0.0,
    this.legacySavingsAccountId,
    this.targetDate,
    this.createdAt,
    this.linkedCertificates = const [],
    this.linkedGoldAccounts = const [],
  });

  factory SavingsGoalModel.fromJson(Map<String, dynamic> json) {
    final rawCerts = json['linkedCertificates'] as List<dynamic>? ?? const [];
    final rawGolds = json['linkedGoldAccounts'] as List<dynamic>? ?? const [];
    return SavingsGoalModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'EGP',
      targetAmount: (json['targetAmount'] as num?)?.toDouble() ?? 0.0,
      contributedAmount: (json['contributedAmount'] as num?)?.toDouble() ?? 0.0,
      legacyAccountBalance:
          (json['legacyAccountBalance'] as num?)?.toDouble() ?? 0.0,
      totalContributedAmount:
          (json['totalContributedAmount'] as num?)?.toDouble() ?? 0.0,
      linkedCertificatesBalance:
          (json['linkedCertificatesBalance'] as num?)?.toDouble() ?? 0.0,
      linkedGoldBalance:
          (json['linkedGoldBalance'] as num?)?.toDouble() ?? 0.0,
      totalProgressAmount:
          (json['totalProgressAmount'] as num?)?.toDouble() ?? 0.0,
      legacySavingsAccountId: (json['legacySavingsAccountId'] as num?)?.toInt(),
      targetDate: json['targetDate'] != null
          ? DateTime.tryParse(json['targetDate'].toString())
          : null,
      createdAt: (json['createdAt'] ?? json['CreatedAt']) != null
          ? DateTime.tryParse(
              (json['createdAt'] ?? json['CreatedAt']).toString(),
            )
          : null,
      linkedCertificates: rawCerts
          .whereType<Map<String, dynamic>>()
          .map(GoalLinkedCertificateItem.fromJson)
          .toList(),
      linkedGoldAccounts: rawGolds
          .whereType<Map<String, dynamic>>()
          .map(GoalLinkedGoldItem.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'currency': currency,
    'targetAmount': targetAmount,
    'contributedAmount': contributedAmount,
    'legacyAccountBalance': legacyAccountBalance,
    'totalContributedAmount': totalContributedAmount,
    'linkedCertificatesBalance': linkedCertificatesBalance,
    'linkedGoldBalance': linkedGoldBalance,
    'totalProgressAmount': totalProgressAmount,
    if (legacySavingsAccountId != null)
      'legacySavingsAccountId': legacySavingsAccountId,
    if (targetDate != null) 'targetDate': targetDate!.toIso8601String(),
  };

  /// True when total progress (direct + linked assets) reaches targetAmount > 0.
  bool get isCompleted => targetAmount > 0 && totalProgressAmount >= targetAmount;

  /// True when completed ONLY because of linked assets while direct cash < targetAmount.
  bool get isCompletedViaLinkedAssetsOnly =>
      isCompleted && totalContributedAmount < targetAmount;

  /// Evaluates status against targetAmount, targetDate, and current progress.
  SavingsGoalStatus evaluateStatus({DateTime? now}) {
    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);
    if (isCompleted) return SavingsGoalStatus.completed;
    if (targetDate == null) return SavingsGoalStatus.onTrack;
    final targetDay = DateTime(targetDate!.year, targetDate!.month, targetDate!.day);
    if (targetDay.isBefore(today)) {
      return SavingsGoalStatus.overdue;
    }
    // Behind check: compare actual progress ratio vs expected elapsed ratio if > 0,
    // or simply if days remaining <= 30 and < 80% funded (when createdAt isn't tracked).
    final daysRemaining = targetDay.difference(today).inDays;
    final progressRatio = targetAmount > 0 ? (totalProgressAmount / targetAmount) : 0.0;
    if (daysRemaining <= 30 && progressRatio < 0.75) {
      return SavingsGoalStatus.behind;
    }
    return SavingsGoalStatus.onTrack;
  }

  /// Remaining amount needed to hit [targetAmount], clamped >= 0.
  double get remainingAmount =>
      (targetAmount - totalProgressAmount) > 0 ? (targetAmount - totalProgressAmount) : 0.0;

  /// Required monthly savings pace until [targetDate], or null if no future deadline or already completed.
  double? requiredMonthlyPace({DateTime? now}) {
    if (targetDate == null || isCompleted || remainingAmount <= 0) return null;
    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);
    final targetDay = DateTime(targetDate!.year, targetDate!.month, targetDate!.day);
    final days = targetDay.difference(today).inDays;
    if (days <= 0) return null;
    final months = days / 30.0;
    return months >= 1.0 ? (remainingAmount / months) : remainingAmount;
  }

  AccountItem toGoalAccountItem() {
    return AccountItem(
      id: 'goal_$id',
      name: name,
      type: 'savings',
      balance: totalContributedAmount,
      icon: Icons.savings_outlined,
      currency: currency,
      targetSavingsGoal: targetAmount > 0 ? targetAmount : null,
      targetDate: targetDate,
      savingsGoalId: id,
      legacySavingsAccountId: legacySavingsAccountId,
      linkedCertificatesBalance: linkedCertificatesBalance,
      linkedCertificates: linkedCertificates,
      linkedGoldBalance: linkedGoldBalance,
      linkedGoldAccounts: linkedGoldAccounts,
      createdAt: createdAt,
    );
  }
}

/// Merges financial [accounts] with independent [goals] for Home display:
/// - Independent goals appear as `'goal_<id>'` items (no ID collision with `Account.id`).
/// - Legacy `savings` accounts already backed by a synced `SavingsGoal` are shown ONCE
///   as their unified `SavingsGoal` card (preserving balance & legacy ID without duplication).
List<AccountItem> mergeAccountsAndSavingsGoals(
  List<AccountItem> accounts,
  List<SavingsGoalModel> goals,
) {
  final coveredLegacyIds = goals
      .where((g) => g.legacySavingsAccountId != null)
      .map((g) => g.legacySavingsAccountId!)
      .toSet();

  final result = <AccountItem>[];
  for (final acc in accounts) {
    if (acc.isSavingsGoal) {
      final legacyId = acc.legacySavingsAccountId ?? int.tryParse(acc.id);
      if (legacyId != null && coveredLegacyIds.contains(legacyId)) {
        continue;
      }
    }
    result.add(acc);
  }

  for (final g in goals) {
    result.add(g.toGoalAccountItem());
  }

  final hasAnyCreatedAt = result.any((item) => item.createdAt != null);
  if (hasAnyCreatedAt && result.length > 1) {
    final indexed = result.asMap().entries.toList();
    indexed.sort((a, b) {
      if (a.value.isMain && !b.value.isMain) return -1;
      if (!a.value.isMain && b.value.isMain) return 1;
      final ca = a.value.createdAt;
      final cb = b.value.createdAt;
      if (ca != null && cb != null) {
        final cmp = ca.compareTo(cb);
        if (cmp != 0) return cmp;
      } else if (ca != null) {
        return -1;
      } else if (cb != null) {
        return 1;
      }
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }
  return result;
}

/// Keeps goal cards visible when the goals request fails but accounts refresh.
List<AccountItem> mergeAccountsAndCachedSavingsGoals(
  List<AccountItem> accounts,
  List<AccountItem> cachedAccounts,
) {
  final cachedGoals = cachedAccounts
      .where((a) => a.savingsGoalId != null)
      .toList();
  final coveredLegacyIds = cachedGoals
      .where((a) => a.legacySavingsAccountId != null)
      .map((a) => a.legacySavingsAccountId!)
      .toSet();
  return [
    for (final account in accounts)
      if (!(account.isSavingsGoal &&
          coveredLegacyIds.contains(int.tryParse(account.id))))
        account,
    ...cachedGoals,
  ];
}
