import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../constants/inventory_theme.dart';
import '../../models/inventory_stock.dart';
import '../../models/invoice_scan.dart';
import '../../models/stock_receive.dart';
import '../../services/inventory_store.dart';
import '../../services/offline_inventory_store.dart';
import '../../services/invoice_scan_service.dart';
import '../../utils/inventory_categories.dart';
import '../../utils/inventory_query.dart';
import '../../utils/inventory_stock_ops.dart';
import '../../utils/product_image.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/inventory/ingredient_detail_sheet.dart';
import '../../widgets/inventory/ingredient_table.dart';
import '../../widgets/inventory/inventory_action_bar.dart';
import '../../widgets/inventory/inventory_header.dart';
import '../../widgets/inventory/inventory_stats.dart';
import '../../widgets/inventory/inventory_toolbar.dart';
import '../../widgets/inventory/invoice_scan_sheet.dart';
import '../../widgets/inventory/receive_ingredient_sheet.dart';
import '../invoice_review.dart';

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key, this.initialReview, this.store});

  final InvoiceScanResult? initialReview;
  final InventoryStore? store;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  final ImagePicker _picker = ImagePicker();
  InvoiceScanService? _scanService;
  bool _scanning = false;
  String _scanStatus = 'Scanning invoice...';
  List<int>? _lastImageBytes;
  String? _lastMimeType;
  final Set<String> _receivedInvoiceNumbers = {};
  late final InventoryStore _store;
  final List<InventoryStockItem> _items = [];
  bool _loading = true;
  bool _openedInitialReview = false;
  String? _loadError;
  final TextEditingController _search = TextEditingController();
  String _category = '';
  InventoryStockFilter _filter = InventoryStockFilter.all;
  InventorySort _sort = InventorySort.nameAsc;

  int get _productCount => inventoryProductCount(_items);

  int get _lowStockCount => inventoryLowStockCount(_items);

  int get _inStockCount => inventoryInStockCount(_items);

  int get _outOfStockCount => inventoryOutOfStockCount(_items);

  List<String> get _categories =>
      mergeInventoryCategories(inventoryCategories(_items));

  List<InventoryStockItem> get _visibleItems => queryInventoryLots(
    items: _items,
    search: _search.text,
    filter: _filter,
    category: _category,
    sort: _sort,
  );

  Future<void> _adjustQuantity(InventoryStockItem item, double delta) async {
    final index = inventoryLotIndex(
      _items,
      name: item.name,
      batchLot: item.batchLot,
      expiry: item.expiry,
    );
    if (index == -1) return;
    final current = _items[index];
    final next = current.quantity + delta;
    if (next < 0) return;
    final updated = current.copyWith(
      quantity: next,
      updatedAt: DateTime.now(),
    );
    setState(() => _items[index] = updated);
    await _persistLot(updated, index: index);
  }

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? OfflineInventoryStore();
    _loadStock();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadStock() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final snapshot = await _store.load();
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(snapshot.items);
        _receivedInvoiceNumbers
          ..clear()
          ..addAll(snapshot.receivedInvoiceNumbers);
        _loading = false;
      });
      final invoice = widget.initialReview;
      if (invoice != null && !_openedInitialReview) {
        _openedInitialReview = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openReview(invoice, fromScan: true);
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Unable to load inventory. Please try again.';
      });
    }
  }

  Future<bool> _persistLot(InventoryStockItem item, {int? index}) async {
    try {
      final saved = await _store.saveLot(item);
      if (!mounted) return false;
      setState(() {
        if (index != null && index >= 0 && index < _items.length) {
          _items[index] = saved;
        } else {
          final existing = _items.indexWhere(
            (stock) =>
                stock.id != null && saved.id != null
                    ? stock.id == saved.id
                    : stock.name.toLowerCase() == saved.name.toLowerCase() &&
                          stock.batchLot == saved.batchLot &&
                          sameStockDay(stock.expiry, saved.expiry),
          );
          if (existing == -1) {
            _items.add(saved);
          } else {
            _items[existing] = saved;
          }
        }
      });
      return true;
    } catch (_) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unable to save inventory. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      await _loadStock();
      return false;
    }
  }

  Future<void> _receiveIngredients() async {
    final result = await showModalBottomSheet<ProductFormResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => ReceiveIngredientSheet(
        imageUrlFor: _store.imageUrl,
        categories: _categories,
      ),
    );
    if (result == null || !mounted) return;
    final received = result.item;

    final index = inventoryLotIndex(
      _items,
      name: received.name,
      batchLot: received.batchLot,
      expiry: received.expiry,
    );
    final toSave = index == -1
        ? received
        : _items[index].copyWith(
            quantity: _items[index].quantity + received.quantity,
            unit: received.unit,
            parLevel: received.parLevel,
            unitPrice: received.unitPrice,
            updatedAt: received.updatedAt,
            location: received.location,
            supplier: received.supplier,
            qtyReceived:
                (_items[index].qtyReceived ?? _items[index].quantity) +
                received.quantity,
          );
    final saved = await _persistLot(toSave, index: index == -1 ? null : index);
    if (!saved || !mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${received.name} received.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    await _applyProductImage(toSave, result);
  }

  Future<void> _editItem(InventoryStockItem item) async {
    final result = await showModalBottomSheet<ProductFormResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => ReceiveIngredientSheet(
        item: item,
        imageUrlFor: _store.imageUrl,
        categories: _categories,
      ),
    );
    if (result == null || !mounted) return;
    final updated = result.item;

    final index = _items.indexWhere((stock) => stock.id == item.id);
    final saved = await _persistLot(
      updated.copyWith(
        id: item.id,
        ingredientId: item.ingredientId,
        qtyReceived: item.qtyReceived,
        imagePath: item.imagePath,
      ),
      index: index == -1 ? null : index,
    );
    if (!saved || !mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${updated.name} updated.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    await _applyProductImage(
      updated.copyWith(
        id: item.id,
        ingredientId: item.ingredientId,
        imagePath: item.imagePath,
      ),
      result,
    );
  }

  Future<void> _applyProductImage(
    InventoryStockItem item,
    ProductFormResult result,
  ) async {
    if (!result.removeImage && result.imageBytes == null) return;
    InventoryStockItem? current;
    for (final stock in _items) {
      if (item.id != null && stock.id == item.id) {
        current = stock;
        break;
      }
      if (stock.name.toLowerCase() == item.name.toLowerCase() &&
          stock.batchLot == item.batchLot &&
          sameStockDay(stock.expiry, item.expiry)) {
        current = stock;
      }
    }
    current ??= item;
    try {
      final saved = result.removeImage
          ? await _store.removeProductImage(current)
          : await _store.uploadProductImage(
              item: current,
              bytes: result.imageBytes!,
              mimeType: result.imageMimeType ?? '',
              fileName: result.imageFileName ?? 'product.jpg',
            );
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _items.length; i++) {
          final stock = _items[i];
          final sameProduct = saved.ingredientId != null
              ? stock.ingredientId == saved.ingredientId
              : stock.name.toLowerCase() == saved.name.toLowerCase();
          if (sameProduct) {
            _items[i] = stock.copyWith(
              imagePath: saved.imagePath,
              clearImagePath: saved.imagePath == null,
            );
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is ProductImageException
          ? error.message
          : 'The product was saved, but the image could not be uploaded.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
        );
    }
  }

  Future<void> _removeItem(InventoryStockItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${item.name}?'),
        content: const Text(
          'This removes the ingredient from the current stock list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: inventoryLow),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _store.deleteLot(item);
      if (!mounted) return;
      setState(() => _items.removeWhere((stock) => stock.id == item.id));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unable to remove this ingredient. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${item.name} removed.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _scanInvoice() async {
    final action = await showInvoiceScanSheet(context);
    if (!mounted || action == null) return;
    if (action == InvoiceScanAction.manual) {
      await _openReview(InvoiceScanResult.manual(), fromScan: false);
      return;
    }
    await _pickAndScan(
      action == InvoiceScanAction.camera ? ImageSource.camera : ImageSource.gallery,
    );
  }

  Future<void> _pickAndScan(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 2000,
      );
      if (file == null || !mounted) return;
      setState(() {
        _scanning = true;
        _scanStatus = 'Preparing invoice image...';
      });
      final bytes = await file.readAsBytes();
      _lastImageBytes = bytes;
      _lastMimeType = mimeTypeForImage(file.mimeType, file.name);
      await _scanSelectedImage();
    } catch (_) {
      if (!mounted) return;
      setState(() => _scanning = false);
      await _showScanFailure(
        'The invoice image could not be opened. Try another photo or enter the invoice manually.',
      );
    }
  }

  Future<void> _scanSelectedImage() async {
    final bytes = _lastImageBytes;
    final mimeType = _lastMimeType;
    if (bytes == null || mimeType == null) return;
    if (bytes.length > 8 * 1024 * 1024) {
      setState(() => _scanning = false);
      await _showScanFailure(
        'The invoice image is larger than 8 MB. Choose a smaller photo.',
      );
      return;
    }

    setState(() {
      _scanning = true;
      _scanStatus = 'Scanning invoice...';
    });

    try {
      final result = await (_scanService ??= InvoiceScanService()).scan(
        bytes: bytes,
        mimeType: mimeType,
      );
      if (!mounted) return;
      setState(() => _scanning = false);
      await _openReview(result, fromScan: true);
    } on InvoiceScanException catch (error) {
      if (!mounted) return;
      setState(() => _scanning = false);
      await _showScanFailure(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _scanning = false);
      await _showScanFailure(
        'Unable to scan the invoice. Check your connection and try again.',
      );
    }
  }

  Future<void> _showScanFailure(String message) async {
    final action = await showInvoiceScanFailureDialog(
      context: context,
      message: message,
      canRetry: _lastImageBytes != null,
    );

    if (!mounted || action == null) return;
    switch (action) {
      case InvoiceScanFailureAction.retry:
        await _scanSelectedImage();
      case InvoiceScanFailureAction.chooseAnother:
        await _scanInvoice();
      case InvoiceScanFailureAction.manual:
        await _openReview(InvoiceScanResult.manual(), fromScan: false);
      case InvoiceScanFailureAction.close:
        break;
    }
  }

  Future<void> _openReview(
    InvoiceScanResult invoice, {
    required bool fromScan,
  }) async {
    final result = await Navigator.of(context).push<StockReceiveResult>(
      MaterialPageRoute(
        builder: (_) => InvoiceReviewPage(
          invoice: invoice,
          stockItems: stockMatchTargets(_items),
          receivedInvoiceNumbers: _receivedInvoiceNumbers,
          fromScan: fromScan,
        ),
      ),
    );
    if (!mounted || result == null) return;
    await _applyReceiveResult(result);
  }

  Future<void> _applyReceiveResult(StockReceiveResult result) async {
    final invoiceNumber = result.invoice.invoiceNumber?.trim() ?? '';
    if (invoiceNumber.isNotEmpty &&
        _receivedInvoiceNumbers.contains(invoiceNumber)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This invoice was already received. Stock was not changed.'),
        ),
      );
      return;
    }

    final plan = planInvoiceReceive(items: _items, result: result);
    for (final lot in plan.pending) {
      final saved = await _persistLot(lot);
      if (!saved) return;
    }

    if (invoiceNumber.isNotEmpty &&
        (plan.received.isNotEmpty || plan.added.isNotEmpty)) {
      try {
        await _store.markInvoiceReceived(invoiceNumber);
        _receivedInvoiceNumbers.add(invoiceNumber);
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Stock was saved, but the invoice number could not be recorded.'),
          ),
        );
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(invoiceReceiveMessage(plan.received, plan.added))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return EyeFlowScaffold(
      header: const InventoryHeader(),
      child: Stack(
        children: [
          Column(
            children: [
              InventoryTitleBar(onBack: () => Navigator.of(context).maybePop()),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  children: [
                    const Text(
                      'Manage and monitor your ingredient stock.',
                      style: TextStyle(color: inventoryMuted, height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _scanning ? null : _receiveIngredients,
                        style: FilledButton.styleFrom(
                          backgroundColor: inventoryGreen,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'Add Ingredient',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: InventoryStatCard(
                            label: 'Total Ingredients',
                            value: '$_productCount',
                            icon: Icons.inventory_2_outlined,
                            iconColor: inventoryGreen,
                            valueColor: inventoryInk,
                            background: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InventoryStatCard(
                            label: 'In Stock',
                            value: '$_inStockCount',
                            icon: Icons.check_circle_outline,
                            iconColor: inventoryGreen,
                            valueColor: inventoryGreenDark,
                            background: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: InventoryStatCard(
                            label: 'Low Stock',
                            value: '$_lowStockCount',
                            icon: Icons.warning_amber_rounded,
                            iconColor: const Color(0xFFC2410C),
                            valueColor: const Color(0xFFC2410C),
                            background: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InventoryStatCard(
                            label: 'Out of Stock',
                            value: '$_outOfStockCount',
                            icon: Icons.remove_shopping_cart_outlined,
                            iconColor: inventoryLow,
                            valueColor: inventoryLow,
                            background: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    InventoryToolbar(
                      searchController: _search,
                      category: _category,
                      categories: _categories,
                      filter: _filter,
                      sort: _sort,
                      onSearchChanged: (_) => setState(() {}),
                      onClearSearch: () {
                        _search.clear();
                        setState(() {});
                      },
                      onCategoryChanged: (value) => setState(() => _category = value),
                      onFilterChanged: (value) => setState(() => _filter = value),
                      onSortChanged: (value) => setState(() => _sort = value),
                    ),
                    const SizedBox(height: 14),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: CircularProgressIndicator(color: inventoryGreen),
                        ),
                      )
                    else if (_loadError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Column(
                          children: [
                            Text(
                              _loadError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: inventoryMuted),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: _loadStock,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      )
                    else if (_items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: Text(
                            'No ingredients in stock yet.',
                            style: TextStyle(color: inventoryMuted),
                          ),
                        ),
                      )
                    else if (_visibleItems.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: Text(
                            'No ingredients match the current search or filters.',
                            style: TextStyle(color: inventoryMuted),
                          ),
                        ),
                      )
                    else
                      IngredientTable(
                        items: _visibleItems,
                        allItems: _items,
                        imageUrlFor: _store.imageUrl,
                        onView: (item) => showIngredientDetailSheet(
                          context: context,
                          item: item,
                          status: inventoryLotStatus(_items, item),
                          imageUrl: _store.imageUrl(item.imagePath),
                        ),
                        onEdit: _editItem,
                        onRemove: _removeItem,
                        onIncrease: (item) => _adjustQuantity(item, 1),
                        onDecrease: (item) => _adjustQuantity(item, -1),
                      ),
                  ],
                ),
              ),
              InventoryActionBar(
                onScan: _scanning ? () {} : _scanInvoice,
              ),
            ],
          ),
          if (_scanning) InvoiceScanOverlay(status: _scanStatus),
        ],
      ),
    );
  }
}
