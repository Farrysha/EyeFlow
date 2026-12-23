import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../app_shell.dart';

/// Kept as a named widget because the inventory pages use it, but the bar
/// itself is now the shared one so every screen matches.
class InventoryHeader extends StatelessWidget {
  const InventoryHeader({super.key});

  @override
  Widget build(BuildContext context) => const EyeFlowHeader();
}

class InventoryTitleBar extends StatelessWidget {
  const InventoryTitleBar({
    super.key,
    required this.onBack,
    this.title = 'Ingredient Inventory',
    this.safeArea = false,
  });

  final VoidCallback onBack;
  final String title;
  final bool safeArea;

  @override
  Widget build(BuildContext context) {
    final bar = Column(
      children: [
        SizedBox(
          height: 52,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: onBack,
                icon: const Icon(Icons.chevron_left, size: 30, color: inventoryInk),
              ),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: inventoryInk,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: inventoryLine),
      ],
    );
    return ColoredBox(
      color: Colors.white,
      child: safeArea ? SafeArea(bottom: false, child: bar) : bar,
    );
  }
}
