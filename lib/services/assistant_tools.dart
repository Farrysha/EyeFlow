import 'package:supabase_flutter/supabase_flutter.dart';

/// Read-only lookups the model may request. They run as the signed-in user,
/// so row-level security applies.
Map<String, dynamic> _tool(String name, String description,
        [Map<String, dynamic> props = const {}]) =>
    {
      'type': 'function',
      'function': {
        'name': name,
        'description': description,
        'parameters': {
          'type': 'object',
          'properties': props,
          'required': props.keys.toList(),
        },
      },
    };

final assistantTools = [
  _tool('get_stock',
      'Remaining stock, par (minimum) level and low flag of every ingredient'),
  _tool('get_recent_production',
      'Latest 50 production records: batch, product, stage, units, wastage, status, time'),
  _tool('get_batch', 'Details of one batch, and shows its card to the user', {
    'batch_code': {'type': 'string', 'description': 'e.g. B-2043'},
  }),
];

class ToolResult {
  const ToolResult(this.data, {this.card});
  final Object data;
  final Map<String, String>? card;
}

const _logs = 'production_logs';
const _columns = 'batch_no, stage_name, qty_produced, qty_wasted, '
    'wastage_reason, status, logged_at, products(product_name), '
    'production_ingredients(qty_used, ingredients(current_unit_cost))';

num _num(Object? v) => v is num ? v : num.tryParse('$v') ?? 0;

Future<ToolResult> runTool(String name, Map<String, dynamic> args) async {
  final db = Supabase.instance.client;
  switch (name) {
    case 'get_stock':
      final rows = await db.from('ingredients').select(
          'name, unit_of_measure, par_level, ingredient_batch(qty_remaining, expiry_date)');
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return ToolResult([
        for (final r in rows)
          () {
            var stock = 0.0;
            for (final lot in (r['ingredient_batch'] as List? ?? [])) {
              final expiry = DateTime.tryParse('${lot['expiry_date']}');
              if (expiry != null && expiry.isBefore(today)) continue;
              stock += _num(lot['qty_remaining']);
            }
            return {
              'name': r['name'],
              'unit': r['unit_of_measure'],
              'in_stock': stock,
              'par_level': r['par_level'],
              'low': stock < _num(r['par_level']),
            };
          }(),
      ]);

    case 'get_recent_production':
      final rows = await db
          .from(_logs)
          .select(_columns)
          .order('logged_at', ascending: false)
          .limit(50);
      return ToolResult({
        'today': DateTime.now().toIso8601String().substring(0, 10),
        'records': [
          for (final r in rows)
            {
              'batch': r['batch_no'],
              'product': r['products']?['product_name'],
              'stage': r['stage_name'],
              'units': r['qty_produced'],
              'wasted': r['qty_wasted'],
              'status': r['status'],
              'wastage_reason': r['wastage_reason'],
              'time': DateTime.tryParse('${r['logged_at']}')?.toLocal().toString(),
            },
        ],
      });

    case 'get_batch':
      final code = '${args['batch_code']}'.trim();
      // batch_no is unique. ilike makes the match ignore case.
      final r = await db.from(_logs).select(_columns).ilike('batch_no', code).maybeSingle();
      if (r == null) return const ToolResult({'error': 'No such batch'});
      final units = _num(r['qty_produced']);
      final wasted = _num(r['qty_wasted']);
      // Same costing rule as the Reports screen.
      final used = r['production_ingredients'] as List? ?? [];
      final cost = used.fold<num>(
          0,
          (sum, i) =>
              sum + _num(i['qty_used']) * _num(i['ingredients']?['current_unit_cost']));
      final total = units + wasted;
      final card = {
        'PRODUCT': '${r['products']?['product_name'] ?? '-'}',
        'UNITS': '$units',
        'COST': used.isEmpty ? '-' : 'RM ${cost.toStringAsFixed(2)}',
        'WASTAGE': total == 0 ? '-' : '${(wasted / total * 100).toStringAsFixed(1)}%',
        'STATUS': '${r['status']}',
      };
      return ToolResult(card, card: card);

    default:
      return const ToolResult({'error': 'Unknown tool'});
  }
}
