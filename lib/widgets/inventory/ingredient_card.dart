import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../models/inventory_stock.dart';
import '../../utils/inventory_format.dart';
import '../../utils/stock_value.dart';

class IngredientCard extends StatelessWidget {
  const IngredientCard({
    super.key,
    required this.item,
    required this.imageUrl,
    required this.lowStock,
    required this.onEdit,
    required this.onRemove,
    required this.onIncrease,
    required this.onDecrease,
  });

  final InventoryStockItem item;
  final String? imageUrl;
  final bool lowStock;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  @override
  Widget build(BuildContext context) {
    final low = lowStock;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: inventoryLine),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IngredientThumb(name: item.name, imageUrl: imageUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.packLabel.isEmpty || item.packLabel == item.unit
                          ? '${item.name} · ${item.batchLot}'
                          : '${item.name} (${item.packLabel}) · ${item.batchLot}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: inventoryInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _QtyButton(
                          tooltip: 'Decrease ${item.name} ${item.batchLot}',
                          icon: Icons.remove,
                          onPressed: item.quantity <= 0 ? null : onDecrease,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            '${formatInventoryQty(item.quantity)} ${item.unit}',
                            style: const TextStyle(
                              fontSize: 22,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: inventoryGreenDark,
                            ),
                          ),
                        ),
                        _QtyButton(
                          tooltip: 'Increase ${item.name} ${item.batchLot}',
                          icon: Icons.add,
                          onPressed: onIncrease,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: low ? inventoryLowBg : inventoryMint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  low ? 'Low Stock' : 'In Stock',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: low ? inventoryLow : inventoryGreen,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit ${item.name} ${item.batchLot}',
                onPressed: onEdit,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, color: inventoryGreenDark),
              ),
              IconButton(
                tooltip: 'Remove ${item.name} ${item.batchLot}',
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline, color: inventoryLow),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: inventoryLine),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Column(
              children: [
                _DetailRow(
                  label: 'Price per unit',
                  value: formatUnitPrice(item.unitPrice, item.unit),
                ),
                const SizedBox(height: 6),
                _DetailRow(
                  label: 'Total stock value',
                  value: formatRm(item.totalStockValue),
                ),
                const SizedBox(height: 6),
                _DetailRow(
                  label: 'Minimum stock level',
                  value: '${formatInventoryQty(item.parLevel)} ${item.unit}',
                ),
                const SizedBox(height: 6),
                _DetailRow(label: 'Batch / Lot', value: item.batchLot),
                const SizedBox(height: 6),
                _DetailRow(
                  label: 'Expiry Date',
                  value: formatInventoryDate(item.expiry),
                ),
                const SizedBox(height: 6),
                _DetailRow(label: 'Storage Location', value: item.location),
                const SizedBox(height: 6),
                _DetailRow(
                  label: 'Supplier',
                  value: item.supplier.trim().isEmpty ? '—' : item.supplier,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: inventoryMint,
        foregroundColor: inventoryGreenDark,
        disabledBackgroundColor: inventoryPage,
        disabledForegroundColor: inventoryMuted,
        minimumSize: const Size(32, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 18),
    );
  }
}

class IngredientThumb extends StatelessWidget {
  const IngredientThumb({super.key, required this.name, this.imageUrl});

  final String name;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final look = inventoryThumbLook(name);
    final url = imageUrl?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 56,
        height: 56,
        color: look.$2,
        child: url.isEmpty
            ? Icon(look.$1, color: look.$3, size: 28)
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(look.$1, color: look.$3, size: 28),
              ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: inventoryMuted),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: inventoryInk,
          ),
        ),
      ],
    );
  }
}
