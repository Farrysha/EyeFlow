import 'package:flutter/material.dart';

import '../../models/invoice_scan.dart';
import '../../models/stock_receive.dart';
import '../../utils/ingredient_match.dart';
import '../../utils/pack_size.dart';
import '../../utils/stock_value.dart';

class InvoiceReceiveLineState {
  InvoiceReceiveLineState({
    required this.item,
    required this.action,
    required this.matchedName,
    required this.packMismatch,
    required this.batch,
    required this.expiry,
  });

  final InvoiceItemDraft item;
  StockReceiveAction action;
  String? matchedName;
  final bool packMismatch;
  final TextEditingController batch;
  final TextEditingController expiry;

  factory InvoiceReceiveLineState.fromItem({
    required InvoiceItemDraft item,
    required List<StockMatchTarget> stockItems,
    required bool alreadyReceived,
    required String invoiceNumber,
  }) {
    final name = item.name?.trim() ?? '';
    final matchedName = matchKnownIngredient(
      name,
      stockItems.map((stock) => stock.name).toList(),
    );
    final match = findStockMatch(stockItems, matchedName);
    final mismatch = match != null &&
        packSizesDiffer(
          invoiceName: name,
          invoiceUnit: item.unit ?? '',
          stockName: match.name,
          stockPackLabel: match.packLabel,
          stockUnit: match.unit,
        );
    final missingQuantity = item.quantity == null;
    final action = alreadyReceived || missingQuantity
        ? StockReceiveAction.skip
        : match == null || mismatch
            ? StockReceiveAction.addNew
            : StockReceiveAction.receive;
    return InvoiceReceiveLineState(
      item: item,
      action: action,
      matchedName: matchedName,
      packMismatch: mismatch,
      batch: TextEditingController(text: invoiceNumber),
      expiry: TextEditingController(),
    );
  }

  StockMatchTarget? matchIn(List<StockMatchTarget> stockItems) {
    return findStockMatch(stockItems, matchedName);
  }

  StockMatchTarget? matchingLot(List<StockMatchTarget> stockItems) {
    final product = matchIn(stockItems);
    final expiryDate = parseStockDate(expiry.text);
    final batchLot = batch.text.trim();
    if (product == null || expiryDate == null || batchLot.isEmpty) return null;
    for (final stock in stockItems) {
      if (stock.name == product.name &&
          stock.batchLot == batchLot &&
          sameStockDay(stock.expiry, expiryDate)) {
        return stock;
      }
    }
    return null;
  }

  void dispose() {
    batch.dispose();
    expiry.dispose();
  }
}

StockMatchTarget? findStockMatch(
  List<StockMatchTarget> stockItems,
  String? name,
) {
  if (name == null) return null;
  for (final stock in stockItems) {
    if (stock.name == name) return stock;
  }
  return null;
}

String invoicePackWarning(InvoiceItemDraft item, StockMatchTarget match) {
  final invoicePack = extractPackSize(item.name ?? '');
  final stockPack =
      extractPackSize(match.packLabel) ?? extractPackSize(match.name);
  final invoiceUnit = (item.unit ?? '').trim();
  if (invoicePack != null && stockPack != null && !invoicePack.sameAs(stockPack)) {
    return 'The invoice pack is ${invoicePack.label}, but ${match.name} is stocked as ${match.displayName}. Add it as a new product, or receive it into the existing item.';
  }
  return 'The invoice unit is $invoiceUnit, but ${match.name} is stocked in ${match.unit}. Add it as a new product, or receive it into the existing item.';
}
