import '../utils/stock_value.dart';

class InvoiceItemDraft {
  InvoiceItemDraft({
    this.name,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.totalPrice,
    this.minStock,
    this.location,
    this.expiryDate,
    this.supplier,
  });

  String? name;
  double? quantity;
  String? unit;
  double? unitPrice;
  double? totalPrice;
  double? minStock;
  String? location;
  String? expiryDate;
  String? supplier;

  factory InvoiceItemDraft.fromJson(Map<String, dynamic> json) {
    return InvoiceItemDraft(
      name: _text(json['name']),
      quantity: _number(json['quantity']),
      unit: _text(json['unit']),
      unitPrice: _number(json['unitPrice']),
      totalPrice: _number(json['totalPrice']),
      minStock: _number(json['minStock']),
      location: _text(json['location']),
      expiryDate: _text(json['expiryDate']),
      supplier: _text(json['supplier']),
    );
  }

  factory InvoiceItemDraft.blank() => InvoiceItemDraft();
}

class InvoiceScanResult {
  InvoiceScanResult({
    this.supplierName,
    this.invoiceNumber,
    this.invoiceDate,
    List<InvoiceItemDraft>? items,
    this.subtotal,
    this.tax,
    this.grandTotal,
  }) : items = items ?? <InvoiceItemDraft>[];

  String? supplierName;
  String? invoiceNumber;
  String? invoiceDate;
  List<InvoiceItemDraft> items;
  double? subtotal;
  double? tax;
  double? grandTotal;

  factory InvoiceScanResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return InvoiceScanResult(
      supplierName: _text(json['supplierName']),
      invoiceNumber: _text(json['invoiceNumber']),
      invoiceDate: _text(json['invoiceDate']),
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((item) => InvoiceItemDraft.fromJson(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : <InvoiceItemDraft>[],
      subtotal: _number(json['subtotal']),
      tax: _number(json['tax']),
      grandTotal: _number(json['grandTotal']),
    );
  }

  factory InvoiceScanResult.manual() {
    return InvoiceScanResult(items: [InvoiceItemDraft.blank()]);
  }
}

String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

double? _number(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return parseStockNumber(value);
  return null;
}
