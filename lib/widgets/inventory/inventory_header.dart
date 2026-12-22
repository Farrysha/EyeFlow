import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';

class InventoryHeader extends StatelessWidget {
  const InventoryHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Colors.black,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Center(
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
                children: [
                  TextSpan(
                    text: 'EYE ',
                    style: TextStyle(color: Colors.white),
                  ),
                  TextSpan(
                    text: 'FLOW',
                    style: TextStyle(color: Color(0xFFFF1A1A)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class InventoryTitleBar extends StatelessWidget {
  const InventoryTitleBar({
    super.key,
    required this.onBack,
    this.title = 'Ingredients',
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: inventoryInk,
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
