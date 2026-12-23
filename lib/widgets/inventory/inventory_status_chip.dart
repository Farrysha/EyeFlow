import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../utils/inventory_query.dart';

class InventoryStatusChip extends StatelessWidget {
  const InventoryStatusChip({super.key, required this.status});

  final InventoryStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = switch (status) {
      InventoryStatus.inStock => (inventoryMint, inventoryGreen),
      InventoryStatus.lowStock => (const Color(0xFFFFF4E8), const Color(0xFFC2410C)),
      InventoryStatus.outOfStock => (inventoryLowBg, inventoryLow),
      InventoryStatus.expiringSoon => (inventoryWarnBg, inventoryWarn),
      InventoryStatus.expired => (const Color(0xFFF3E8E8), const Color(0xFF7F1D1D)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colors.$2,
        ),
      ),
    );
  }
}
