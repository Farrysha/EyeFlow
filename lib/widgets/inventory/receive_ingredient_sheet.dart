import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../constants/inventory_theme.dart';
import '../../models/inventory_stock.dart';
import '../../utils/inventory_categories.dart';
import '../../utils/inventory_format.dart';
import '../../utils/product_image.dart';
import '../../utils/stock_value.dart';

class ProductFormResult {
  const ProductFormResult({
    required this.item,
    this.imageBytes,
    this.imageMimeType,
    this.imageFileName,
    this.removeImage = false,
  });

  final InventoryStockItem item;
  final List<int>? imageBytes;
  final String? imageMimeType;
  final String? imageFileName;
  final bool removeImage;
}

class ReceiveIngredientSheet extends StatefulWidget {
  const ReceiveIngredientSheet({
    super.key,
    this.item,
    required this.imageUrlFor,
    this.categories = inventoryDefaultCategories,
  });

  final InventoryStockItem? item;
  final String? Function(String? path) imageUrlFor;
  final List<String> categories;

  @override
  State<ReceiveIngredientSheet> createState() => _ReceiveIngredientSheetState();
}

class _ReceiveIngredientSheetState extends State<ReceiveIngredientSheet> {
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  late final TextEditingController _minQuantity;
  late final TextEditingController _price;
  late final TextEditingController _batch;
  late final TextEditingController _location;
  late final TextEditingController _supplier;
  late final TextEditingController _unit;
  late DateTime _expiry;
  late List<String> _categories;
  late String _category;
  String? _error;
  List<int>? _imageBytes;
  String? _imageMimeType;
  String? _imageFileName;
  bool _removeImage = false;
  final ImagePicker _picker = ImagePicker();

  bool get _editing => widget.item != null;
  bool get _hasExistingImage =>
      !_removeImage &&
      _imageBytes == null &&
      (widget.item?.imagePath?.trim().isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    _quantity = TextEditingController(
      text: item == null ? '' : formatInventoryQty(item.quantity),
    );
    _minQuantity = TextEditingController(
      text: item == null ? '20' : formatInventoryQty(item.parLevel),
    );
    _price = TextEditingController(
      text: item == null || item.unitPrice == 0
          ? ''
          : item.unitPrice.toStringAsFixed(2),
    );
    _batch = TextEditingController(text: item?.batchLot ?? '');
    _location = TextEditingController(text: item?.location ?? '');
    _supplier = TextEditingController(text: item?.supplier ?? '');
    _unit = TextEditingController(text: item?.unit ?? 'kg');
    _expiry = item?.expiry ?? DateTime(2027, 1, 1);
    _category = item?.category.trim().isNotEmpty == true
        ? item!.category.trim()
        : inventoryDefaultCategory;
    _categories = mergeInventoryCategories([...widget.categories, _category]);
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _minQuantity.dispose();
    _price.dispose();
    _batch.dispose();
    _location.dispose();
    _supplier.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _expiry = picked);
  }

  Future<void> _pickImage() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final mime = normalizeProductImageMime(file.mimeType, file.name);
      validateProductImage(bytes: bytes, mimeType: mime, fileName: file.name);
      setState(() {
        _imageBytes = bytes;
        _imageMimeType = mime;
        _imageFileName = file.name;
        _removeImage = false;
        _error = null;
      });
    } on ProductImageException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'The image could not be opened. Try another file.');
    }
  }

  void _save() {
    final name = _name.text.trim();
    final quantity = parseStockNumber(_quantity.text);
    final minQuantity = parseStockNumber(_minQuantity.text);
    final unitPrice = parseStockNumber(_price.text) ?? 0;
    final unit = _unit.text.trim();
    final batch = _batch.text.trim();
    final location = _location.text.trim();
    final supplier = _supplier.text.trim();
    final category = _category.trim();

    if (name.isEmpty ||
        quantity == null ||
        minQuantity == null ||
        unit.isEmpty ||
        batch.isEmpty ||
        location.isEmpty ||
        category.isEmpty) {
      setState(() => _error = 'Please complete all required fields.');
      return;
    }
    if ((!_editing && quantity <= 0) ||
        (_editing && quantity < 0) ||
        minQuantity < 0 ||
        unitPrice < 0) {
      setState(() => _error = 'Please enter a valid quantity.');
      return;
    }

    final existing = widget.item;
    Navigator.of(context).pop(
      ProductFormResult(
        item: InventoryStockItem(
          id: existing?.id,
          ingredientId: existing?.ingredientId,
          name: name,
          packLabel: existing != null && existing.unit == unit
              ? existing.packLabel
              : unit,
          sku: existing?.sku ?? '',
          category: category,
          quantity: quantity,
          unit: unit,
          parLevel: minQuantity,
          unitPrice: unitPrice,
          updatedAt: DateTime.now(),
          batchLot: batch,
          expiry: _expiry,
          location: location,
          supplier: supplier,
          qtyReceived: existing?.qtyReceived,
          imagePath: _removeImage ? null : existing?.imagePath,
        ),
        imageBytes: _imageBytes,
        imageMimeType: _imageMimeType,
        imageFileName: _imageFileName,
        removeImage: _removeImage,
      ),
    );
  }

  Widget _imagePreview() {
    if (_imageBytes != null) {
      return Image.memory(
        Uint8List.fromList(_imageBytes!),
        height: 120,
        width: double.infinity,
        fit: BoxFit.cover,
      );
    }
    final url = widget.imageUrlFor(widget.item?.imagePath);
    if (_hasExistingImage && url != null) {
      return Image.network(
        url,
        height: 120,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox(
          height: 120,
          child: Center(child: Text('Image preview unavailable')),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _editing ? 'Edit Ingredient' : 'Add Ingredient',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: inventoryInk,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Ingredient',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantity,
                    decoration: const InputDecoration(
                      labelText: 'Quantity',
                      hintText: '25',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _unit,
                    decoration: const InputDecoration(
                      labelText: 'Unit',
                      hintText: 'Litres',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _minQuantity,
              decoration: const InputDecoration(
                labelText: 'Minimum stock',
                hintText: '10 litres',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _price,
              decoration: const InputDecoration(
                labelText: 'Price per unit',
                hintText: 'RM 6.50 / litre',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _batch,
              decoration: const InputDecoration(
                labelText: 'Batch / Lot',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _location,
              decoration: const InputDecoration(
                labelText: 'Storage Location',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _supplier,
              decoration: const InputDecoration(
                labelText: 'Supplier',
                hintText: 'ABC Dairy Supplier',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              key: ValueKey('category-$_category-${_categories.length}'),
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final name in _categories)
                  DropdownMenuItem(value: name, child: Text(name)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _pickExpiry,
              child: Text('Expiry Date: ${formatInventoryDate(_expiry)}'),
            ),
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Product image (optional)',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: inventoryInk,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_imageBytes != null || _hasExistingImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _imagePreview(),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image_outlined),
                    label: Text(
                      _imageBytes != null || _hasExistingImage
                          ? 'Replace image'
                          : 'Upload image',
                    ),
                  ),
                ),
                if (_imageBytes != null || _hasExistingImage) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => setState(() {
                      _imageBytes = null;
                      _imageMimeType = null;
                      _imageFileName = null;
                      _removeImage = widget.item?.imagePath != null;
                    }),
                    child: const Text('Remove'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'JPG, JPEG, PNG, or WebP up to 5 MB.',
              style: TextStyle(fontSize: 12, color: inventoryMuted),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: inventoryLow,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: inventoryGreen,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_editing ? 'Save changes' : 'Save receipt'),
            ),
          ],
        ),
      ),
    );
  }
}
