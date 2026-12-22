import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';
import 'invoice_review_editors.dart';

class InvoiceSectionCard extends StatelessWidget {
  const InvoiceSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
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
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: inventoryInk,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class InvoiceReviewItemCard extends StatelessWidget {
  const InvoiceReviewItemCard({
    super.key,
    required this.index,
    required this.item,
    required this.newProduct,
    required this.onRemove,
  });

  final int index;
  final InvoiceReviewEditors item;
  final bool newProduct;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: inventoryPage,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Item ${index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: inventoryInk,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove item ${index + 1}',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline, color: inventoryMuted),
              ),
            ],
          ),
          InvoiceReviewField(
            controller: item.name,
            label: 'Ingredient name',
            missing: item.name.text.trim().isEmpty,
            warning: newProduct ? 'This will be added as a new product.' : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InvoiceReviewField(
                  controller: item.quantity,
                  label: 'Quantity',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  missing: parseInvoiceNumber(item.quantity.text) == null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InvoiceReviewField(
                  controller: item.unit,
                  label: 'Unit',
                  hint: 'bag',
                  missing: item.unit.text.trim().isEmpty,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InvoiceReviewField(
                  controller: item.unitPrice,
                  label: 'Unit price',
                  hint: 'RM 68.00',
                  missing: parseInvoiceNumber(item.unitPrice.text) == null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InvoiceReviewField(
                  controller: item.totalPrice,
                  label: 'Amount',
                  hint: 'RM 1,360.00',
                  missing: parseInvoiceNumber(item.totalPrice.text) == null &&
                      invoiceLineTotal(item) == null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class InvoiceReviewField extends StatelessWidget {
  const InvoiceReviewField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.missing = false,
    this.warning,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final bool missing;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final showWarning = missing || warning != null;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: warning ?? (missing ? 'Missing or unreadable' : null),
        helperStyle: const TextStyle(color: inventoryWarn),
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: showWarning ? inventoryWarn : inventoryLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: showWarning ? inventoryWarn : inventoryGreen,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}

class InvoiceNoticeCard extends StatelessWidget {
  const InvoiceNoticeCard({
    super.key,
    required this.background,
    required this.child,
  });

  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}
