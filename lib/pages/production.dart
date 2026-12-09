// EyeFlow – UI-04 Production Tracking (FR-02)
//
// One page of the app. Open it from the Home Dashboard with:
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductionPage()));

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
// Data (replace with Supabase / Provider data later – see FR-02, FR-05)
// ─────────────────────────────────────────────────────────────────────────────
const _products = [
  'Cheese Puffs',
  'Corn Curls',
  'Potato Sticks',
  'Spicy Rings',
];

const _stages = ['Prep', 'Mixing', 'Baking', 'Cooling', 'Packed'];

// Ingredient master list that can be added with "+ Add Ingredients".
const _ingredientMaster = [
  'Wheat Flour',
  'Sugar',
  'Butter',
  'Corn Grits',
  'Palm Oil',
  'Salt',
  'Seasoning Powder',
];

class IngredientEntry {
  IngredientEntry({required this.name, required double qty, this.unit = 'kg'})
    : controller = TextEditingController(text: _fmt(qty));

  final String name;
  final String unit;
  final TextEditingController controller;

  double get qty => double.tryParse(controller.text) ?? 0;
  set qty(double v) => controller.text = _fmt(v);

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  void dispose() => controller.dispose();
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────
class ProductionPage extends StatefulWidget {
  const ProductionPage({super.key});

  @override
  State<ProductionPage> createState() => _ProductionPageState();
}

class _ProductionPageState extends State<ProductionPage> {
  String? _product;
  final _batchController = TextEditingController(text: 'PRD-2026-089');
  int _stage = 0;

  final List<IngredientEntry> _ingredients = [
    IngredientEntry(name: 'Wheat Flour', qty: 10),
    IngredientEntry(name: 'Sugar', qty: 2.5),
    IngredientEntry(name: 'Butter', qty: 5),
  ];

  final _outputController = TextEditingController();
  final _wastageController = TextEditingController();

  @override
  void dispose() {
    _batchController.dispose();
    _outputController.dispose();
    _wastageController.dispose();
    for (final i in _ingredients) {
      i.dispose();
    }
    super.dispose();
  }

  // ── actions ────────────────────────────────────────────────────────────────
  void _advanceStage() {
    if (_stage < _stages.length - 1) setState(() => _stage++);
  }

  void _changeQty(IngredientEntry item, double delta) {
    setState(() {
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
        .where((n) => !_ingredients.any((i) => i.name == n))
        .toList();

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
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
                'Add Ingredient',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              if (available.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'All ingredients have been added.',
                    style: TextStyle(color: AppColors.textGrey),
                  ),
                )
              else
                for (final name in available)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(name),
                    trailing: const Icon(Icons.add, color: AppColors.red),
                    onTap: () => Navigator.pop(ctx, name),
                  ),
            ],
          ),
        ),
      ),
    );

    if (picked != null) {
      setState(() => _ingredients.add(IngredientEntry(name: picked, qty: 1)));
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();

    final output = double.tryParse(_outputController.text.trim()) ?? 0;

    // Validation rules from SRS FR-02
    if (_product == null || _outputController.text.trim().isEmpty) {
      _toast('Please complete all required production fields.');
      return;
    }
    if (output <= 0 || _ingredients.any((i) => i.qty <= 0)) {
      _toast('Please enter a value greater than zero.');
      return;
    }
    if (_ingredients.isEmpty) {
      _toast('Please add at least one ingredient.');
      return;
    }

    // TODO: save to Supabase with status "Pending" (queue locally if offline – FR-07)
    _toast(
      'Production record ${_batchController.text} submitted. Status: Pending.',
      success: true,
    );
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
                    _batchDetailCard(),
                    const SizedBox(height: 14),
                    _productionStageCard(),
                    const SizedBox(height: 14),
                    _ingredientsCard(),
                    const SizedBox(height: 14),
                    _outputWastageCard(),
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
                  child: DropdownButton<String>(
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
                        DropdownMenuItem(value: p, child: Text(p)),
                    ],
                    onChanged: (v) => setState(() => _product = v),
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
              child: _IngredientRow(
                item: item,
                onMinus: () => _changeQty(item, -0.5),
                onPlus: () => _changeQty(item, 0.5),
                onRemove: () => _removeIngredient(item),
                onChanged: () => setState(() {}),
              ),
            ),
          const SizedBox(height: 2),
          _SoftRedButton(label: '+ Add Ingredients', onPressed: _addIngredient),
        ],
      ),
    );
  }

  // ── Output & Wastage ───────────────────────────────────────────────────────
  Widget _outputWastageCard() {
    return _SectionCard(
      title: 'Output & Wastage',
      child: Row(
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
              label: 'Wastage / Reason',
              child: _FilledTextField(
                controller: _wastageController,
                hint: 'Input',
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
            onPressed: _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Submit Production Record',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
