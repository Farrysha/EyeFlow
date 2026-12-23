import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import '../../utils/inventory_query.dart';

class InventoryToolbar extends StatelessWidget {
  const InventoryToolbar({
    super.key,
    required this.searchController,
    required this.category,
    required this.categories,
    required this.filter,
    required this.sort,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onCategoryChanged,
    required this.onFilterChanged,
    required this.onSortChanged,
  });

  final TextEditingController searchController;
  final String category;
  final List<String> categories;
  final InventoryStockFilter filter;
  final InventorySort sort;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<InventoryStockFilter> onFilterChanged;
  final ValueChanged<InventorySort> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: 'Search by ingredient name or ID',
            prefixIcon: const Icon(Icons.search, color: inventoryMuted),
            suffixIcon: searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: onClearSearch,
                    icon: const Icon(Icons.close, color: inventoryMuted),
                  ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: inventoryLine),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: inventoryLine),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Dropdown<String>(
          label: 'Category',
          value: category,
          items: [
            const DropdownMenuItem(value: '', child: Text('All categories')),
            for (final name in categories)
              DropdownMenuItem(value: name, child: Text(name)),
          ],
          onChanged: onCategoryChanged,
        ),
        const SizedBox(height: 10),
        _Dropdown<InventoryStockFilter>(
          label: 'Stock status',
          value: filter,
          items: [
            for (final option in InventoryStockFilter.values)
              DropdownMenuItem(value: option, child: Text(option.label)),
          ],
          onChanged: onFilterChanged,
        ),
        const SizedBox(height: 10),
        _Dropdown<InventorySort>(
          label: 'Sort by',
          value: sort,
          items: [
            for (final option in InventorySort.values)
              DropdownMenuItem(value: option, child: Text(option.label)),
          ],
          onChanged: onSortChanged,
        ),
      ],
    );
  }
}

class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      key: ValueKey('$label-$value-${items.length}'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inventoryLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: inventoryLine),
        ),
      ),
      items: items,
      onChanged: (selected) {
        if (selected != null) onChanged(selected);
      },
    );
  }
}
