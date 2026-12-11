import 'package:flutter/material.dart';
import 'package:my_wallet/features/wallet/data/models/wallet_models.dart';

/// Shows the account recorded on the transaction, with its icon when available.
class InferredWalletLabel extends StatelessWidget {
  final WalletTransaction transaction;
  final bool isDarkMode;
  final String? accountName;
  final IconData? accountIcon;

  const InferredWalletLabel({
    super.key,
    required this.transaction,
    required this.isDarkMode,
    this.accountName,
    this.accountIcon,
  });

  @override
  Widget build(BuildContext context) {
    final name = accountName?.trim().isNotEmpty == true
        ? accountName!.trim()
        : transaction.accountName?.trim();
    if (name == null || name.isEmpty) return const SizedBox.shrink();

    final color = isDarkMode
        ? const Color(0xFFA1A1AA)
        : const Color(0xFF71717A);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          accountIcon ?? Icons.account_balance_wallet_outlined,
          size: 11.5,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
