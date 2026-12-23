import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';

class InventoryActionBar extends StatelessWidget {
  const InventoryActionBar({
    super.key,
    required this.onScan,
  });

  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: onScan,
              style: OutlinedButton.styleFrom(
                foregroundColor: inventoryInk,
                side: const BorderSide(color: inventoryLine),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(
                Icons.document_scanner_outlined,
                color: inventoryGreen,
              ),
              label: const Text(
                'Scan Supplier Invoice (OCR)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
