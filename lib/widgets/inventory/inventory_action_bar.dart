import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';

class InventoryActionBar extends StatelessWidget {
  const InventoryActionBar({
    super.key,
    required this.onReceive,
    required this.onScan,
  });

  final VoidCallback onReceive;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: onReceive,
                  style: FilledButton.styleFrom(
                    backgroundColor: inventoryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text(
                    'Receive Ingredients',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onScan,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: inventoryGreenDark,
                    side: const BorderSide(color: inventoryGreen, width: 1.4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.document_scanner_outlined, color: inventoryGreen),
                          SizedBox(width: 8),
                          Text(
                            'Scan Supplier Invoice (OCR)',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: inventoryInk,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Scan or upload an invoice to extract ingredients information using AI',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.25,
                          color: inventoryMuted,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
