import 'package:my_wallet/features/wallet/presentation/widgets/home_tab_models.dart';

/// Handles tapping an `asset_valuation_reminder` push notification payload.
/// Validates `accountId`, looks up the target account (including archived fallback),
/// and routes active assets to [onOpenValuation] while safely reporting
/// invalid, deleted, or archived accounts via [onError].
Future<void> handleAssetValuationReminderTap({
  required Map<String, dynamic> data,
  required bool isAr,
  required List<AccountItem> cachedAccounts,
  required Future<List<AccountItem>> Function() fetchAllAccounts,
  required void Function(AccountItem target) onOpenValuation,
  required void Function(AccountItem target) onOpenMetal,
  required void Function(AccountItem target) onOpenFinancial,
  required void Function(String message) onError,
}) async {
  if (data['type']?.toString() != 'asset_valuation_reminder') return;

  final rawId = data['accountId']?.toString().trim() ?? '';
  if (rawId.isEmpty || int.tryParse(rawId) == null) {
    onError(
      isAr
          ? 'تعذر فتح تذكير الأصل؛ المعرّف غير صالح.'
          : 'Could not open asset reminder; invalid account ID.',
    );
    return;
  }

  AccountItem? target = cachedAccounts.cast<AccountItem?>().firstWhere(
    (a) => a?.id == rawId,
    orElse: () => null,
  );

  if (target == null) {
    try {
      final all = await fetchAllAccounts();
      target = all.cast<AccountItem?>().firstWhere(
        (a) => a?.id == rawId,
        orElse: () => null,
      );
    } catch (_) {}
  }

  if (target == null) {
    onError(
      isAr
          ? 'تعذر العثور على هذا الأصل؛ ربما تم حذفه.'
          : 'Asset not found; it may have been deleted.',
    );
    return;
  }

  if (target.isArchived) {
    onError(
      isAr
          ? 'هذا الأصل مؤرشف ولا يمكن تسجيل تقييم جديد له.'
          : 'This asset is archived and cannot be revalued.',
    );
    return;
  }

  if (target.isAsset) {
    onOpenValuation(target);
  } else if (target.isMetal) {
    onOpenMetal(target);
  } else {
    onOpenFinancial(target);
  }
}
