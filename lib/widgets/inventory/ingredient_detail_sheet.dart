import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../models/inventory_stock.dart';
import '../../utils/ingredient_code.dart';
import '../../utils/inventory_format.dart';
import '../../utils/inventory_query.dart';
import '../../utils/stock_value.dart';
import 'ingredient_card.dart';
import 'inventory_status_chip.dart';

Future<void> showIngredientDetailSheet({
  required BuildContext context,
  required InventoryStockItem item,
  required InventoryStatus status,
  required String? imageUrl,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IngredientThumb(name: item.name, imageUrl: imageUrl),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: inventoryInk,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ingredientDisplayId(item.sku),
                          style: const TextStyle(
                            color: inventoryMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InventoryStatusChip(status: status),
                ],
              ),
              const SizedBox(height: 18),
              _Detail(label: 'Category', value: item.category),
              _Detail(
                label: 'Quantity',
                value: '${formatInventoryQty(item.quantity)} ${item.unit}',
              ),
              _Detail(
                label: 'Minimum stock',
                value: '${formatInventoryQty(item.parLevel)} ${item.unit}',
              ),
              _Detail(label: 'Batch / Lot', value: item.batchLot),
              _Detail(label: 'Expiry date', value: formatInventoryDate(item.expiry)),
              _Detail(
                label: 'Price per unit',
                value: formatUnitPrice(item.unitPrice, item.unit),
              ),
              _Detail(label: 'Total stock value', value: formatRm(item.totalStockValue)),
              _Detail(label: 'Storage location', value: item.location),
              _Detail(
                label: 'Supplier',
                value: item.supplier.trim().isEmpty ? '—' : item.supplier,
              ),
              if (item.packLabel.trim().isNotEmpty)
                _Detail(label: 'Pack', value: item.packLabel),
            ],
          ),
        ),
      );
    },
  );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: inventoryMuted)),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: inventoryInk,
            ),
          ),
        ],
      ),
    );
  }
}
