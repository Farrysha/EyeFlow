import 'package:flutter/material.dart';

import '../../models/invoice_scan.dart';
import '../../utils/inventory_format.dart';
import '../../utils/stock_value.dart';

class InvoiceReviewEditors {
  InvoiceReviewEditors({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.totalPrice,
  });

  final TextEditingController name;
  final TextEditingController quantity;
  final TextEditingController unit;
  final TextEditingController unitPrice;
  final TextEditingController totalPrice;

  factory InvoiceReviewEditors.fromDraft(InvoiceItemDraft draft) {
    return InvoiceReviewEditors(
      name: TextEditingController(text: draft.name ?? ''),
      quantity: TextEditingController(text: formatInvoiceNumber(draft.quantity)),
      unit: TextEditingController(text: draft.unit ?? ''),
      unitPrice: TextEditingController(text: formatInvoiceNumber(draft.unitPrice)),
      totalPrice: TextEditingController(text: formatInvoiceNumber(draft.totalPrice)),
    );
  }

  bool get isBlank =>
      name.text.trim().isEmpty &&
      quantity.text.trim().isEmpty &&
      unit.text.trim().isEmpty &&
      unitPrice.text.trim().isEmpty &&
      totalPrice.text.trim().isEmpty;

  void addListener(VoidCallback listener) {
    name.addListener(listener);
    quantity.addListener(listener);
    unit.addListener(listener);
    unitPrice.addListener(listener);
    totalPrice.addListener(listener);
  }

  void clear() {
    name.clear();
    quantity.clear();
    unit.clear();
    unitPrice.clear();
    totalPrice.clear();
  }

  void dispose() {
    name.dispose();
    quantity.dispose();
    unit.dispose();
    unitPrice.dispose();
    totalPrice.dispose();
  }
}

double? parseInvoiceNumber(String value) => parseStockNumber(value);

double? invoiceLineTotal(InvoiceReviewEditors item) {
  final total = parseInvoiceNumber(item.totalPrice.text);
  if (total != null) return total;
  final quantity = parseInvoiceNumber(item.quantity.text);
  final unitPrice = parseInvoiceNumber(item.unitPrice.text);
  if (quantity == null || unitPrice == null) return null;
  return quantity * unitPrice;
}
