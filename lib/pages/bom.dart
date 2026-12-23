// EyeFlow –Bills of Materials (FR-05, UC-07 and UC-08, Management)
//
// One of the page that open from Home Dashboard Page.
// Lets a manager pick a product, set up its recipes and calculate raw materials needed for production.
// Read and saves through BomProvider
// Accessible by Management
//
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/bom_provider.dart';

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
      appBar: AppBar(
        backgroundColor: AppPalette.shell,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text.rich(
          TextSpan(
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
            children: [
              TextSpan(
                text: 'EYE ',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: 'FLOW',
                style: TextStyle(color: AppPalette.brand),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Text(
              'BILLS OF MATERIALS',
              style: TextStyle(
                fontSize: 20,
                height: 1.1,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
                color: Color(0xFF1A1D26),
              ),
            ),
          ),
          Expanded(
            child: bom.loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      DropdownButtonFormField<Product>(
                        initialValue: bom.selected,
                        decoration: const InputDecoration(
                          labelText: 'Product',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final p in bom.products)
                            DropdownMenuItem(value: p, child: Text(p.name)),
                        ],
                        onChanged: bom.selectProduct,
                      ),
                      const SizedBox(height: 16),
                      if (bom.selected != null) ...[
                        Text(
                          'Recipe (per 1 batch)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < bom.lines.length; i++)
                          _LineEditor(key: ObjectKey(bom.lines[i]), index: i),
                        TextButton.icon(
                          onPressed: bom.addLine,
                          icon: const Icon(Icons.add),
                          label: const Text('Add ingredient'),
                        ),
                        // FR-05 Action and AC-01 : validate the recipes then save it to database
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: bom.save,
                            child: const Text('Save recipe'),
                          ),
                        ),
                        const Divider(height: 32),
                        Text(
                          'Calculate requirements',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        // FR-05 AC-02 (UC-08): required quantity = quantity per unit x production quantity
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _prodQty,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Number of batches',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              height: 48,
                              child: FilledButton.tonal(
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                                onPressed: () => bom.calculate(
                                  double.tryParse(_prodQty.text) ?? 0,
                                ),
                                child: const Text('Calculate'),
                              ),
                            ),
                          ],
                        ),
                        for (final e in bom.calculated.entries)
                          ListTile(
                            dense: true,
                            title: Text(
                              bom.ingredientById(e.key)?.name ?? e.key,
                            ),
                            trailing: Text(
                              '${e.value.toStringAsFixed(2)} ${bom.ingredientById(e.key)?.unit ?? ''}',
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

/// one recipe row: ingredient, production stage and quantity per unit
class _LineEditor extends StatelessWidget {
  final int index;
  const _LineEditor({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final bom = context.watch<BomProvider>();
    final line = bom.lines[index];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: line.ingredientId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Ingredient'),
                    items: [
                      for (final i in bom.ingredients)
                        DropdownMenuItem(
                          value: i.id,
                          child: Text('${i.name} (${i.unit})'),
                        ),
                    ],
                    onChanged: (v) {
                      line.ingredientId = v;
                      bom.touch();
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => bom.removeLine(index),
                ),
              ],
            ),
            const SizedBox (height: 12),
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
                    decoration: const InputDecoration(
                      labelText: 'Qty / unit                     ',
                    ),
                    onChanged: (v) => line.qtyPerUnit = double.tryParse(v) ?? 0,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
