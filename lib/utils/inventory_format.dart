import 'package:flutter/material.dart';

import '../constants/inventory_theme.dart';

String formatInventoryQty(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toString();

String formatInventoryDate(DateTime date) =>
    '${date.day} ${inventoryMonths[date.month - 1]} ${date.year}';

(IconData, Color, Color) inventoryThumbLook(String name) {
  final key = name.toLowerCase();
  if (key.contains('flour')) {
    return (Icons.grain, const Color(0xFFF4EFE6), const Color(0xFF8A6A3B));
  }
  if (key.contains('sugar')) {
    return (Icons.cookie_outlined, const Color(0xFFF7F1E8), const Color(0xFFB08968));
  }
  if (key.contains('oil')) {
    return (Icons.water_drop_outlined, const Color(0xFFFFF6D8), const Color(0xFFC49212));
  }
  if (key.contains('butter')) {
    return (Icons.breakfast_dining_outlined, const Color(0xFFFFF8E8), const Color(0xFFC4A15A));
  }
  if (key.contains('milk')) {
    return (Icons.local_drink_outlined, const Color(0xFFEAF4FF), const Color(0xFF3D7EA6));
  }
  return (Icons.inventory_2_outlined, inventoryMint, inventoryGreen);
}

String formatInvoiceNumber(double? value) {
  if (value == null) return '';
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toString();
}
