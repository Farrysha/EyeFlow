// EyeFlow –Bills of Materials (FR-05, UC-07 and UC-08, Management)
//
// One of the page that open from Home Dashboard Page.
// Lets a manager pick a product, set up its recipes and calculate raw materials needed for production.
// Read and saves through BomProvider
//
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/bom_provider.dart';
import '../widgets/app_shell.dart';

// Production stages is in sync with FR-02 so recipes stages and production stages matches.
const _stages = ['Prep', 'Mixing', 'Baking', 'Cooling', 'Packed'];

/// Entry point. Creates a BomProvider and loads products and ingredients
class BomPage extends StatelessWidget {
  const BomPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => BomProvider()..init(),
      child: const _BomView(),
    );
  }
}

class _BomView extends StatefulWidget {
  const _BomView();
  @override
  State<_BomView> createState() => _BomViewState();
}

class _BomViewState extends State<_BomView> {
  final _prodQty = TextEditingController();

  @override
  void dispose() {
    _prodQty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bom = context.watch<BomProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: AppPalette.canvas,
      body: Column(
        children: [
          const EyeFlowHeader(showBack: true),
          Expanded(
            child: bom.loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Bills of Materials',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Product',
                  child: DropdownButtonFormField<Product>(
                    initialValue: bom.selected,
                    isExpanded: true,
                    hint: const Text('Select product'),
                    items: [
                      for (final p in bom.products)
                        DropdownMenuItem(
                          value: p,
                          child: Text(
                            p.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: bom.selectProduct,
                  ),
                ),
                if (bom.selected != null) ...[
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'Recipe (per 1 batch)',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < bom.lines.length; i++) ...[
                          _LineEditor(
                            key: ObjectKey(bom.lines[i]),
                            index: i,
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextButton.icon(
                          onPressed: bom.addLine,
                          icon: const Icon(Icons.add),
                          label: const Text('Add ingredient'),
                        ),
                        const SizedBox(height: 8),
                        // FR-05 AC-01: validate the recipe then save it
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: bom.save,
                            child: const Text('Save recipe'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // FR-05 AC-02 (UC-08): qty per batch x number of batches
                  _SectionCard(
                    title: 'Calculate requirements',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _prodQty,
                          keyboardType:
                          const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Number of batches',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: () => bom.calculate(
                              double.tryParse(_prodQty.text) ?? 0,
                            ),
                            child: const Text('Calculate'),
                          ),
                        ),
                        for (final e in bom.calculated.entries)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              bom.ingredientById(e.key)?.name ?? e.key,
                            ),
                            trailing: Text(
                              '${e.value.toStringAsFixed(2)} ${bom.ingredientById(e.key)?.unit ?? ''}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                // shows FR-05 exception messages and confirmation
                if (bom.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      bom.error!,
                      style: TextStyle(color: cs.error),
                    ),
                  ),
                if (bom.info != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      bom.info!,
                      style: TextStyle(color: cs.primary),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// White titled card, matching Production Tracking and Verification.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// one recipe row: ingredient, production stage and quantity per batch
class _LineEditor extends StatelessWidget {
  final int index;
  const _LineEditor({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final bom = context.watch<BomProvider>();
    final line = bom.lines[index];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ingredient ${index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Remove ingredient',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => bom.removeLine(index),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: bom.ingredientById(line.ingredientId)?.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Ingredient'),
            items: [
              for (final i in bom.ingredients)
                DropdownMenuItem(
                  value: i.id,
                  child: Text(
                    '${i.name} (${i.unit})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              line.ingredientId = v;
              bom.touch();
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: line.stage,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Stage'),
                  items: [
                    for (final s in {..._stages, line.stage})
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      line.stage = v;
                      bom.touch();
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  initialValue: line.qtyPerUnit == 0
                      ? ''
                      : line.qtyPerUnit.toString(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Qty / batch'),
                  onChanged: (v) => line.qtyPerUnit = double.tryParse(v) ?? 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
