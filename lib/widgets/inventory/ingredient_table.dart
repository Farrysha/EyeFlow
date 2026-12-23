import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../models/inventory_stock.dart';
import '../../utils/ingredient_code.dart';
import '../../utils/inventory_format.dart';
import '../../utils/inventory_query.dart';
import 'ingredient_card.dart';
import 'inventory_status_chip.dart';

class IngredientTable extends StatelessWidget {
  const IngredientTable({
    super.key,
    required this.items,
    required this.allItems,
    required this.imageUrlFor,
    required this.onView,
    required this.onEdit,
    required this.onRemove,
    required this.onIncrease,
    required this.onDecrease,
  });

  final List<InventoryStockItem> items;
  final List<InventoryStockItem> allItems;
  final String? Function(String? path) imageUrlFor;
  final ValueChanged<InventoryStockItem> onView;
  final ValueChanged<InventoryStockItem> onEdit;
  final ValueChanged<InventoryStockItem> onRemove;
  final ValueChanged<InventoryStockItem> onIncrease;
  final ValueChanged<InventoryStockItem> onDecrease;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final item in items) ...[
          _IngredientRowCard(
            item: item,
            status: inventoryLotStatus(allItems, item),
            imageUrl: imageUrlFor(item.imagePath),
            onView: () => onView(item),
            onEdit: () => onEdit(item),
            onRemove: () => onRemove(item),
            onIncrease: () => onIncrease(item),
            onDecrease: () => onDecrease(item),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _IngredientRowCard extends StatelessWidget {
  const _IngredientRowCard({
    required this.item,
    required this.status,
    required this.imageUrl,
    required this.onView,
    required this.onEdit,
    required this.onRemove,
    required this.onIncrease,
    required this.onDecrease,
  });

  final InventoryStockItem item;
  final InventoryStatus status;
  final String? imageUrl;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: inventoryLine),
      ),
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
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: inventoryInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ingredientDisplayId(item.sku),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: inventoryInk,
                      ),
                    ),
                    Text(
                      item.batchLot,
                      style: const TextStyle(fontSize: 12, color: inventoryMuted),
                    ),
                  ],
                ),
              ),
              InventoryStatusChip(status: status),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text(item.category, style: const TextStyle(color: inventoryMuted)),
              Text(
                'Min ${formatInventoryQty(item.parLevel)} ${item.unit}',
                style: const TextStyle(color: inventoryMuted),
              ),
              Text(
                formatInventoryDate(item.expiry),
                style: const TextStyle(color: inventoryMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _QuantityCell(
                  item: item,
                  onIncrease: onIncrease,
                  onDecrease: onDecrease,
                ),
              ),
              _Actions(
                item: item,
                onView: onView,
                onEdit: onEdit,
                onRemove: onRemove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuantityCell extends StatelessWidget {
  const _QuantityCell({
    required this.item,
    required this.onIncrease,
    required this.onDecrease,
  });

  final InventoryStockItem item;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Decrease ${item.name} ${item.batchLot}',
          onPressed: item.quantity <= 0 ? null : onDecrease,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: const Icon(Icons.remove, size: 18),
        ),
        Flexible(
          child: Text(
            '${formatInventoryQty(item.quantity)} ${item.unit}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: 'Increase ${item.name} ${item.batchLot}',
          onPressed: onIncrease,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: const Icon(Icons.add, size: 18),
        ),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.item,
    required this.onView,
    required this.onEdit,
    required this.onRemove,
  });

  final InventoryStockItem item;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'View ${item.name} ${item.batchLot}',
          onPressed: onView,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: const Icon(Icons.visibility_outlined, color: inventoryMuted),
        ),
        IconButton(
          tooltip: 'Edit ${item.name} ${item.batchLot}',
          onPressed: onEdit,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: const Icon(Icons.edit_outlined, color: inventoryGreenDark),
        ),
        IconButton(
          tooltip: 'Remove ${item.name} ${item.batchLot}',
          onPressed: onRemove,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: const Icon(Icons.delete_outline, color: inventoryLow),
        ),
      ],
    );
  }
}
