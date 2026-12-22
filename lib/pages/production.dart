// EyeFlow – UI-04 Production Tracking (FR-02)
//
// One page of the app. Open it from the Home Dashboard with:
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductionPage()));

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/production_repository.dart';
import '../models/models.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

// ─────────────────────────────────────────────────────────────────────────────
// Theme / constants
// ─────────────────────────────────────────────────────────────────────────────
class AppColors {
  static const red = Color(0xFFD01C1C);
  static const redSoft = Color(0xFFFFF1F1);
  static const redBorder = Color(0xFFE8A0A0);
  static const background = Color(0xFFF4F6FB);
  static const card = Colors.white;
  static const cardBorder = Color(0xFFDDE3F0);
  static const field = Color(0xFFF3F5FA);
  static const textDark = Color(0xFF151B2E);
  static const textGrey = Color(0xFF8A93A6);
  static const stepIdle = Color(0xFFD5D8DE);
}

// ─────────────────────────────────────────────────────────────────────────────
// Data – products, ingredients and recipes come from Supabase through
// ProductionRepository (cached on the phone for offline use, FR-07).
// ─────────────────────────────────────────────────────────────────────────────

// Kept in sync with the BOM page so recipe stages and production stages match.
const _stages = ['Prep', 'Mixing', 'Baking', 'Cooling', 'Packed'];

const _wastageReasons = [
  'Overbaked',
  'Underbaked',
  'Spillage',
  'Expired',
  'Rejected (QC)',
  'Machine fault',
  'Other',
];

class IngredientEntry {
  IngredientEntry({required this.ingredient, required double qty, this.perUnit})
    : controller = TextEditingController(text: _fmt(qty));

  final Ingredient ingredient;
  final TextEditingController controller;

  /// BOM quantity per unit produced, when this row came from the recipe.
  final double? perUnit;

  /// True once the supervisor changes the quantity by hand, so the BOM
  /// suggestion stops overwriting it.
  bool edited = false;

  /// The ingredient lot this quantity is taken from (FR-02 AC-02).
  IngredientLot? lot;

  String get name => ingredient.name;
  String get unit => ingredient.unit;

  double get qty => double.tryParse(controller.text) ?? 0;
  set qty(double v) => controller.text = _fmt(v);

  static String _fmt(double v) {
    final r = (v * 100).roundToDouble() / 100;
    return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  }

  void dispose() => controller.dispose();
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────
class ProductionPage extends StatefulWidget {
  const ProductionPage({super.key, this.repository});

  /// Where data is loaded from / saved to. Defaults to Supabase.
  final ProductionRepository? repository;

  @override
  State<ProductionPage> createState() => _ProductionPageState();
}

class _ProductionPageState extends State<ProductionPage> {
  late final ProductionRepository _repo =
      widget.repository ?? ProductionRepository();

  // master data
  List<Product> _products = [];
  List<Ingredient> _ingredientMaster = [];
  Map<String, List<BomLine>> _bom = {};
  Map<String, List<IngredientLot>> _lots = {}; // ingredientId -> lots in stock

  // FR-02 output: work-in-progress list for a stage
  String _wipStage = _stages.first;
  List<WorkInProgressItem> _wip = [];
  bool _loading = true;
  String? _loadError;

  // form
  Product? _product;
  final _batchController = TextEditingController(
    text: ProductionRepository.newBatchNo(),
  );
  int _stage = 0;
  final List<IngredientEntry> _ingredients = [];
  final _outputController = TextEditingController();
  final _wastageController = TextEditingController();
  String? _wastageReason;

  // offline queue (FR-07)
  int _pendingSync = 0; // waiting for a connection
  int _flagged = 0; // rejected by the server, kept for review
  bool _submitting = false;
  bool _syncing = false;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    _outputController.addListener(_applyBomSuggestion);
    _loadMasterData();
    // While records are waiting, retry every 20 s so they reach Supabase
    // soon after the connection returns (NFR-03: within 30 s).
    _retryTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_pendingSync > 0 && !_syncing) _syncQueue(silent: true);
    });
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _batchController.dispose();
    _outputController.dispose();
    _wastageController.dispose();
    for (final i in _ingredients) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _loadMasterData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final products = await _repo.loadProducts();
      final ingredients = await _repo.loadIngredients();
      final bom = await _repo.loadBom();
      final lots = await _repo.loadBatches();
      if (!mounted) return;
      setState(() {
        _products = products;
        _ingredientMaster = ingredients;
        _bom = bom;
        _lots = lots;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _loadError = 'Unable to load products. Please check your internet connection and try again.',
      );
    }
    if (!mounted) return;
    setState(() => _loading = false);
    await _syncQueue(silent: true);
    await _loadWip(_stages[_stage]);
  }

  /// Loads the supervisor's Pending records at [stage]. Offline it simply
  /// keeps the last list.
  Future<void> _loadWip(String stage) async {
    setState(() => _wipStage = stage);
    try {
      final items = await _repo.loadWorkInProgress(stage);
      if (mounted && _wipStage == stage) setState(() => _wip = items);
    } catch (_) {
      /* offline – keep what is shown */
    }
  }

  Future<void> _syncQueue({bool silent = false}) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final r = await _repo.syncQueue();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _pendingSync = r.waiting;
      _flagged = r.flagged;
    });
    if (r.newlyFlagged > 0) {
      _toast(
        'Some records could not be synchronised. They remain saved on this device.',
      );
    } else if (r.sent > 0) {
      _toast('${r.sent} offline record(s) synchronised.', success: true);
    } else if (!silent && r.waiting > 0) {
      _toast('Still offline. Records will sync when the connection returns.');
    }
  }

  Future<void> _reviewFlagged() async {
    final records = await _repo.flaggedRecords();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Records that need review',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'The server did not accept these records. They are still '
                'saved on this device. Check the details, then discard the '
                'record and enter it again if needed.',
                style: TextStyle(fontSize: 12, color: AppColors.textGrey),
              ),
              const SizedBox(height: 8),
              for (final (rec, error) in records)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${rec.batchNo} · ${_productName(rec.productId)}',
                  ),
                  subtitle: Text(
                    'Output ${rec.outputQty}, wasted ${rec.wastedQty}\n$error',
                  ),
                  isThreeLine: true,
                  trailing: TextButton(
                    onPressed: () async {
                      await _repo.discardFlagged(rec.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Discard'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    final left = await _repo.flaggedRecords();
    if (mounted) setState(() => _flagged = left.length);
  }

  String _productName(String id) {
    for (final p in _products) {
      if (p.id == id) return p.name;
    }
    return 'Unknown product';
  }

  Ingredient? _ingredientById(String? id) {
    for (final i in _ingredientMaster) {
      if (i.id == id) return i;
    }
    return null;
  }

  // ── actions ────────────────────────────────────────────────────────────────
  /// Selecting a product pre-fills the ingredients from its BOM recipe
  /// (FR-02/FR-05). Quantities are BOM qty per unit × output quantity, and
  /// the supervisor then confirms or adjusts them.
  void _selectProduct(Product? p) {
    if (p != null && (_bom[p.id] ?? const []).isEmpty) {
      _toast(_noRecipeMessage);
    }
    setState(() {
      _product = p;
      for (final i in _ingredients) {
        i.dispose();
      }
      _ingredients.clear();
      if (p == null) return;
      final totals = <String, double>{};
      for (final line in _bom[p.id] ?? const <BomLine>[]) {
        if (line.ingredientId == null) continue;
        totals.update(
          line.ingredientId!,
          (v) => v + line.qtyPerUnit,
          ifAbsent: () => line.qtyPerUnit,
        );
      }
      for (final e in totals.entries) {
        final ing = _ingredientById(e.key);
        if (ing != null) {
          _ingredients.add(
            IngredientEntry(ingredient: ing, qty: e.value, perUnit: e.value)
              ..lot = _defaultLot(ing.id),
          );
        }
      }
      _applyBomSuggestion(rebuild: false);
    });
  }

  /// Soonest-expiring lot that has not expired yet, otherwise the first lot.
  IngredientLot? _defaultLot(String ingredientId) {
    final lots = _lots[ingredientId] ?? const <IngredientLot>[];
    final today = DateTime.now();
    for (final l in lots) {
      if (!l.isExpired(today)) return l;
    }
    return lots.isEmpty ? null : lots.first;
  }

  /// Reloads stock after a save, so remaining quantities stay current.
  Future<void> _reloadLots() async {
    try {
      final lots = await _repo.loadBatches();
      if (mounted) setState(() => _lots = lots);
    } catch (_) {
      /* keep the old list – the server checks stock again anyway */
    }
  }

  static const _insufficientMessage =
      'Insufficient quantity in the selected ingredient batch.';

  static const _noRecipeMessage =
      'No recipe found for this product. Please configure the Bill of Materials first.';

  /// Re-scales untouched BOM rows whenever the output quantity changes.
  void _applyBomSuggestion({bool rebuild = true}) {
    final output = int.tryParse(_outputController.text.trim()) ?? 0;
    for (final i in _ingredients) {
      if (i.perUnit == null || i.edited) continue;
      i.qty = i.perUnit! * (output > 0 ? output : 1);
    }
    if (rebuild && mounted) setState(() {});
  }

  void _advanceStage() {
    if (_stage < _stages.length - 1) {
      setState(() => _stage++);
      _loadWip(_stages[_stage]);
    }
  }

  void _changeQty(IngredientEntry item, double delta) {
    setState(() {
      item.edited = true;
      final next = item.qty + delta;
      item.qty = next < 0 ? 0 : next;
    });
  }

  void _removeIngredient(IngredientEntry item) {
    setState(() => _ingredients.remove(item));
    item.dispose();
  }

  Future<void> _addIngredient() async {
    final available = _ingredientMaster
        .where((m) => !_ingredients.any((i) => i.ingredient.id == m.id))
        .toList();

    final picked = await showModalBottomSheet<Ingredient>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Add Ingredient',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                if (available.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      _ingredientMaster.isEmpty
                          ? 'No ingredients found. Add ingredients in Supabase first.'
                          : 'All ingredients have been added.',
                      style: const TextStyle(color: AppColors.textGrey),
                    ),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final ing in available)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(ing.name),
                            subtitle: Text(ing.unit),
                            trailing: const Icon(
                              Icons.add,
                              color: AppColors.red,
                            ),
                            onTap: () => Navigator.pop(ctx, ing),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (picked != null) {
      setState(
        () => _ingredients.add(
          IngredientEntry(ingredient: picked, qty: 1)
            ..lot = _defaultLot(picked.id),
        ),
      );
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting) return;

    final outputText = _outputController.text.trim();
    final output = int.tryParse(outputText) ?? 0;
    final wasted = int.tryParse(_wastageController.text.trim()) ?? 0;

    // Validation rules from SRS FR-02
    if (_product == null || outputText.isEmpty) {
      _toast('Please complete all required production fields.');
      return;
    }
    if ((_bom[_product!.id] ?? const []).isEmpty) {
      _toast(_noRecipeMessage);
      return;
    }
    if (_ingredients.isEmpty) {
      _toast('Please add at least one ingredient.');
      return;
    }
    if (output <= 0 || _ingredients.any((i) => i.qty <= 0)) {
      _toast('Please enter a value greater than zero.');
      return;
    }
    if (wasted > 0 && _wastageReason == null) {
      _toast('Please select a wastage reason.');
      return;
    }
    // FR-02 pre-condition: every ingredient comes from a registered batch.
    if (_ingredients.any((i) => i.lot == null)) {
      _toast('Please complete all required production fields.');
      return;
    }
    // FR-02 AC-02 / BR-02: never take more than the batch has left.
    if (_ingredients.any((i) => i.qty > i.lot!.qtyRemaining)) {
      _toast(_insufficientMessage);
      return;
    }
    // FR-02 exception: expired batch → warn and ask to confirm.
    final today = DateTime.now();
    for (final i in _ingredients) {
      if (i.lot!.isExpired(today) && !await _confirmExpired(i.lot!)) return;
    }

    final record = ProductionSubmission(
      batchNo: _batchController.text,
      productId: _product!.id,
      stage: _stages[_stage],
      outputQty: output,
      wastedQty: wasted,
      wastageReason: wasted > 0 ? _wastageReason : null,
      ingredients: {for (final i in _ingredients) i.ingredient.id: i.qty},
      batchIds: {for (final i in _ingredients) i.ingredient.id: i.lot!.id},
    );

    setState(() => _submitting = true);
    try {
      final outcome = await _repo.submit(record);
      if (!mounted) return;
      if (outcome == SubmitOutcome.saved) {
        _toast(
          'Production record ${record.batchNo} submitted. Status: Pending.',
          success: true,
        );
      } else {
        _toast(
          'Saved on this device. The record will sync automatically when the connection returns.',
          success: true,
        );
      }
      _resetForm();
      if (outcome == SubmitOutcome.saved) {
        await _syncQueue(silent: true); // we're online – send anything queued
        await _reloadLots();
        await _loadWip(record.stage); // the updated list for that stage
      } else {
        setState(() => _pendingSync++);
      }
    } on PostgrestException catch (e) {
      if (!mounted) return;
      // The server re-checks stock (someone else may have used the batch).
      if (e.message.contains('Insufficient quantity')) {
        _toast(_insufficientMessage);
        await _reloadLots();
      } else {
        _toast('Unable to save production record. Please try again.');
      }
    } catch (_) {
      if (!mounted) return;
      _toast('Unable to save production record. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<bool> _confirmExpired(IngredientLot lot) async {
    final d = lot.expiryDate!;
    final date =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Expired batch'),
        content: Text(
          'This batch expired on $date. Confirm to proceed or select another batch.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Select another batch'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  void _resetForm() {
    setState(() {
      _selectProduct(null);
      _batchController.text = ProductionRepository.newBatchNo();
      _stage = 0;
      _outputController.clear();
      _wastageController.clear();
      _wastageReason = null;
    });
  }

  void _toast(String message, {bool success = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: success ? const Color(0xFF1E8E3E) : AppColors.red,
        ),
      );
  }

  // ── build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const _EyeFlowHeader(),
          Expanded(
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _titleRow(context),
                    const Divider(height: 1, color: AppColors.cardBorder),
                    const SizedBox(height: 14),
                    if (_pendingSync > 0 || _flagged > 0) ...[
                      _syncBanner(),
                      const SizedBox(height: 14),
                    ],
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: LinearProgressIndicator(color: AppColors.red),
                      ),
                    if (_loadError != null) ...[
                      _loadErrorCard(),
                      const SizedBox(height: 14),
                    ],
                    _batchDetailCard(),
                    const SizedBox(height: 14),
                    _productionStageCard(),
                    const SizedBox(height: 14),
                    _ingredientsCard(),
                    const SizedBox(height: 14),
                    _outputWastageCard(),
                    const SizedBox(height: 14),
                    _wipCard(),
                  ],
                ),
              ),
            ),
          ),
          _submitBar(),
        ],
      ),
    );
  }

  Widget _titleRow(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(0, 20, 0, 14),
      child: Text(
        'Production tracking',
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  Widget _syncBanner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF0D58A)),
      ),
      child: Column(
        children: [
          if (_pendingSync > 0)
            Row(
              children: [
                const Icon(Icons.cloud_off, size: 20, color: Color(0xFF9A6B00)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Offline mode: $_pendingSync record(s) pending sync.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _syncing ? null : () => _syncQueue(),
                  child: Text(_syncing ? 'Syncing...' : 'Sync now'),
                ),
              ],
            ),
          if (_flagged > 0)
            Row(
              children: [
                const Icon(Icons.error_outline, size: 20, color: AppColors.red),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '$_flagged record(s) could not be synchronised and need review.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _reviewFlagged,
                  child: const Text('Review'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _loadErrorCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.redSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.redBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _loadError!,
              style: const TextStyle(fontSize: 12, color: AppColors.red),
            ),
          ),
          TextButton(onPressed: _loadMasterData, child: const Text('Retry')),
        ],
      ),
    );
  }

  // ── Batch Detail ───────────────────────────────────────────────────────────
  Widget _batchDetailCard() {
    return _SectionCard(
      title: 'Batch Detail',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 10,
            child: _LabeledField(
              label: 'Select Product',
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: _fieldDecoration(),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<Product>(
                    isExpanded: true,
                    value: _product,
                    hint: const Text(
                      'Select Product',
                      style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                    ),
                    icon: const Icon(
                      Icons.keyboard_arrow_down,
                      size: 20,
                      color: AppColors.textDark,
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textDark,
                    ),
                    items: [
                      for (final p in _products)
                        DropdownMenuItem(
                          value: p,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: _selectProduct,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 11,
            child: _LabeledField(
              label: 'Batch Number',
              child: _FilledTextField(
                controller: _batchController,
                readOnly: true, // auto-assigned by the system
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Production Stage ───────────────────────────────────────────────────────
  Widget _productionStageCard() {
    final isLast = _stage == _stages.length - 1;
    return _SectionCard(
      title: 'Production Stage',
      child: Column(
        children: [
          _StageStepper(stages: _stages, current: _stage),
          const SizedBox(height: 14),
          _SoftRedButton(
            label: isLast ? 'Final Stage Reached' : 'Advance Stage',
            onPressed: isLast ? null : _advanceStage,
          ),
        ],
      ),
    );
  }

  // ── Record Ingredients ─────────────────────────────────────────────────────
  Widget _ingredientsCard() {
    return _SectionCard(
      title: 'Record Ingredients',
      child: Column(
        children: [
          for (final item in _ingredients)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                children: [
                  _IngredientRow(
                    item: item,
                    onMinus: () => _changeQty(item, -0.5),
                    onPlus: () => _changeQty(item, 0.5),
                    onRemove: () => _removeIngredient(item),
                    onChanged: () => setState(() => item.edited = true),
                  ),
                  const SizedBox(height: 6),
                  _lotPicker(item),
                ],
              ),
            ),
          const SizedBox(height: 2),
          _SoftRedButton(label: '+ Add Ingredients', onPressed: _addIngredient),
        ],
      ),
    );
  }

  /// Batch / lot the ingredient is taken from, with what is left (FR-02).
  Widget _lotPicker(IngredientEntry item) {
    final lots = _lots[item.ingredient.id] ?? const <IngredientLot>[];
    if (lots.isEmpty) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'No stock for this ingredient. Receive it in Inventory first.',
          style: TextStyle(fontSize: 11, color: AppColors.red),
        ),
      );
    }
    final today = DateTime.now();
    String label(IngredientLot l) {
      final left = IngredientEntry._fmt(l.qtyRemaining);
      final exp = l.expiryDate == null
          ? ''
          : ' · exp ${l.expiryDate!.day}/${l.expiryDate!.month}/${l.expiryDate!.year}';
      final expired = l.isExpired(today) ? ' (EXPIRED)' : '';
      return 'Lot ${l.lotNumber} · $left ${item.unit} left$exp$expired';
    }

    final over = item.lot != null && item.qty > item.lot!.qtyRemaining;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(8),
        border: over ? Border.all(color: AppColors.red) : null,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<IngredientLot>(
          key: ValueKey('lot-${item.ingredient.id}'),
          isExpanded: true,
          value: lots.contains(item.lot) ? item.lot : null,
          hint: const Text(
            'Select batch / lot',
            style: TextStyle(fontSize: 12, color: AppColors.textGrey),
          ),
          style: const TextStyle(fontSize: 12, color: AppColors.textDark),
          items: [
            for (final l in lots)
              DropdownMenuItem(
                value: l,
                child: Text(label(l), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (l) => setState(() => item.lot = l),
        ),
      ),
    );
  }

  // ── Work in progress (FR-02 output) ────────────────────────────────────────
  Widget _wipCard() {
    String time(DateTime t) =>
        '${t.day}/${t.month} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return _SectionCard(
      title: 'Work in progress · $_wipStage',
      child: _wip.isEmpty
          ? const Text(
              'No pending records at this stage.',
              style: TextStyle(fontSize: 12, color: AppColors.textGrey),
            )
          : Column(
              children: [
                for (final w in _wip)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${w.batchNo} · ${w.productName}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textDark,
                                ),
                              ),
                              Text(
                                '${w.qtyProduced} units · ${time(w.loggedAt)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7E0),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            w.status,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9A6B00),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  // ── Output & Wastage ───────────────────────────────────────────────────────
  Widget _outputWastageCard() {
    return _SectionCard(
      title: 'Output & Wastage',
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _LabeledField(
                  label: 'Output Quantity',
                  child: _FilledTextField(
                    controller: _outputController,
                    hint: 'e.g. 120 units',
                    keyboardType: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _LabeledField(
                  label: 'Wastage Quantity',
                  child: _FilledTextField(
                    controller: _wastageController,
                    hint: 'e.g. 5 units',
                    keyboardType: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _LabeledField(
            label: 'Wastage Reason',
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: _fieldDecoration(),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _wastageReason,
                  hint: const Text(
                    'Select reason (if any wastage)',
                    style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                  ),
                  icon: const Icon(
                    Icons.keyboard_arrow_down,
                    size: 20,
                    color: AppColors.textDark,
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textDark,
                  ),
                  items: [
                    for (final r in _wastageReasons)
                      DropdownMenuItem(value: r, child: Text(r)),
                  ],
                  onChanged: (v) => setState(() => _wastageReason = v),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Submit bar ─────────────────────────────────────────────────────────────
  Widget _submitBar() {
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _submitting || _loading ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              _submitting ? 'Submitting...' : 'Submit Production Record',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Reusable widgets
// ─────────────────────────────────────────────────────────────────────────────
BoxDecoration _fieldDecoration() => BoxDecoration(
  color: AppColors.field,
  borderRadius: BorderRadius.circular(10),
);

class _EyeFlowHeader extends StatelessWidget {
  const _EyeFlowHeader();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
              const Expanded(child: Center(child: _EyeFlowWordmark())),
              const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}

class _EyeFlowWordmark extends StatelessWidget {
  const _EyeFlowWordmark();

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: const TextSpan(
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
        ),
        children: [
          TextSpan(
            text: 'EYE ',
            style: TextStyle(color: Colors.white),
          ),
          TextSpan(
            text: 'FLOW',
            style: TextStyle(color: Color(0xFFFF1A1A)),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _FilledTextField extends StatelessWidget {
  const _FilledTextField({
    required this.controller,
    this.hint,
    this.readOnly = false,
    this.keyboardType,
    this.formatters,
    this.textStyle,
  });

  final TextEditingController controller;
  final String? hint;
  final bool readOnly;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? formatters;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        readOnly: readOnly,
        keyboardType: keyboardType,
        inputFormatters: formatters,
        style:
            textStyle ??
            const TextStyle(fontSize: 13, color: AppColors.textDark),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13, color: AppColors.textGrey),
          filled: true,
          fillColor: AppColors.field,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: AppColors.redBorder,
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _SoftRedButton extends StatelessWidget {
  const _SoftRedButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return SizedBox(
      width: double.infinity,
      height: 34,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.redSoft,
          foregroundColor: AppColors.red,
          side: BorderSide(
            color: enabled ? AppColors.red : AppColors.redBorder,
            width: 1,
          ),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

// ── Stage stepper ────────────────────────────────────────────────────────────
class _StageStepper extends StatelessWidget {
  const _StageStepper({required this.stages, required this.current});

  final List<String> stages;
  final int current;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final half = constraints.maxWidth / (stages.length * 2);
        return Stack(
          children: [
            // connecting line, from first circle centre to last circle centre
            Positioned(
              top: 13,
              left: half,
              right: half,
              child: Container(height: 1, color: AppColors.cardBorder),
            ),
            Row(
              children: [
                for (int i = 0; i < stages.length; i++)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i <= current
                                ? AppColors.red
                                : AppColors.stepIdle,
                          ),
                          child: i < current
                              ? const Icon(
                                  Icons.check,
                                  size: 15,
                                  color: Colors.white,
                                )
                              : Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          stages[i],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: i == current
                                ? AppColors.textDark
                                : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ── Ingredient row ───────────────────────────────────────────────────────────
class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.item,
    required this.onMinus,
    required this.onPlus,
    required this.onRemove,
    required this.onChanged,
  });

  final IngredientEntry item;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            item.name,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textDark,
            ),
          ),
        ),
        _SquareButton(label: '-', onTap: onMinus),
        const SizedBox(width: 8),
        SizedBox(
          width: 62,
          height: 34,
          child: TextField(
            controller: item.controller,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            ],
            onChanged: (_) => onChanged(),
            style: const TextStyle(fontSize: 12, color: AppColors.textDark),
            decoration: InputDecoration(
              isDense: true,
              suffixText: ' ${item.unit}',
              suffixStyle: const TextStyle(
                fontSize: 12,
                color: AppColors.textDark,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 9,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: AppColors.cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: AppColors.red),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _SquareButton(label: '+', onTap: onPlus),
        InkWell(
          onTap: onRemove,
          borderRadius: BorderRadius.circular(12),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(10, 8, 2, 8),
            child: Text(
              'x',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.red,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.field,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }
}
