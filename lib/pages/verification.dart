// EyeFlow - UI-06 Production Verification (FR-03, UC-04, Verification Staff)
//
// Opened from the Home Dashboard. Lists the production records submitted by
// FR-02, lets Verification Staff review one and approve it or reject it with a
// reason. Reads and writes through VerificationProvider, which calls the
// transactional Postgres functions in docs/db/production_verification.sql.
//
// Traceability: FR-03 (AC-01, AC-02), BR-01, BR-06, NFR-05.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/verification_provider.dart';

class _C {
  static const red = Color(0xFFD01C1C);
  static const redSoft = Color(0xFFFFF1F1);
  static const background = Color(0xFFF4F6FB);
  static const cardBorder = Color(0xFFDDE3F0);
  static const field = Color(0xFFF3F5FA);
  static const textDark = Color(0xFF151B2E);
  static const textGrey = Color(0xFF8A93A6);
  static const green = Color(0xFF1E8E3E);
  static const greenSoft = Color(0xFFE8F5EA);
  static const amber = Color(0xFF9A6400);
  static const amberSoft = Color(0xFFFFF4D4);
}

/// Entry point: creates the provider and loads the pending queue.
class VerificationPage extends StatelessWidget {
  const VerificationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => VerificationProvider()..load(),
      child: const _VerificationView(),
    );
  }
}

class _VerificationView extends StatefulWidget {
  const _VerificationView();

  @override
  State<_VerificationView> createState() => _VerificationViewState();
}

class _VerificationViewState extends State<_VerificationView> {
  ProductionStatus _tab = ProductionStatus.pending;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final vp = context.watch<VerificationProvider>();

    // FR-01 AC-02: the queue itself is role-gated, as well as the RPC server-side.
    final allowed = auth.can(Feature.verification);

    // Surface provider messages once per change (FR-03 exception flows).
    final message = vp.error ?? vp.info;
    if (message != null) {
      final isError = vp.error != null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        vp.clearMessages();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              behavior: SnackBarBehavior.floating,
              backgroundColor: isError ? _C.red : _C.green,
            ),
          );
        if (message.contains('Refreshing the list')) vp.refresh();
      });
    }

    return Scaffold(
      backgroundColor: _C.background,
      body: Column(
        children: [
          const _EyeFlowHeader(),
          Expanded(
            child: allowed
                ? _queue(context, vp)
                : const _AccessDenied(),
          ),
        ],
      ),
    );
  }

  Widget _queue(BuildContext context, VerificationProvider vp) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 18, 16, 2),
          child: Text(
            'PRODUCTION VERIFICATION',
            style: TextStyle(
              fontSize: 20,
              height: 1.1,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: _C.textDark,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text(
            'Review submitted floor records, then approve or reject',
            style: TextStyle(fontSize: 13, color: _C.textGrey),
          ),
        ),
        _tabBar(vp),
        Expanded(
          child: RefreshIndicator(
            color: _C.red,
            onRefresh: vp.refresh,
            child: _list(context, vp),
          ),
        ),
      ],
    );
  }

  Widget _tabBar(VerificationProvider vp) {
    Widget chip(ProductionStatus s, String label) {
      final selected = _tab == s;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: SizedBox(
            height: 38,
            child: OutlinedButton(
              onPressed: vp.loading
                  ? null
                  : () {
                setState(() => _tab = s);
                vp.load(status: s);
              },
              style: OutlinedButton.styleFrom(
                backgroundColor: selected ? _C.redSoft : Colors.white,
                foregroundColor: selected ? _C.red : _C.textGrey,
                side: BorderSide(color: selected ? _C.red : _C.cardBorder),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Row(
        children: [
          chip(ProductionStatus.pending, 'Pending'),
          chip(ProductionStatus.verified, 'Verified'),
          chip(ProductionStatus.rejected, 'Rejected'),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, VerificationProvider vp) {
    if (vp.loading) {
      return const Center(child: CircularProgressIndicator(color: _C.red));
    }
    if (vp.records.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 60, 16, 16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Icon(
            switch (_tab) {
              ProductionStatus.pending => Icons.inbox_outlined,
              ProductionStatus.verified => Icons.verified_outlined,
              ProductionStatus.rejected => Icons.cancel_outlined,
            },
            size: 44,
            color: _C.textGrey,
          ),
          const SizedBox(height: 10),
          Text(
            switch (_tab) {
              ProductionStatus.pending =>
              'No production records are waiting for verification.',
              ProductionStatus.verified => 'No verified records yet.',
              ProductionStatus.rejected => 'No rejected records.',
            },
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, color: _C.textGrey),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pull down to refresh.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: _C.textGrey),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: vp.records.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final record = vp.records[i];
        return _RecordCard(
          record: record,
          onTap: () => _openRecord(context, record),
        );
      },
    );
  }

  // FR-03 Action step 2: show the full record before a decision is made.
  Future<void> _openRecord(BuildContext context, ProductionLog record) async {
    final vp = context.read<VerificationProvider>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ChangeNotifierProvider.value(
        value: vp,
        child: _RecordSheet(record: record),
      ),
    );
  }
}

// ─────────────────────────── record card ────────────────────────────────────
class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record, required this.onTap});

  final ProductionLog record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _C.cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        record.batchCode,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _C.textDark,
                        ),
                      ),
                    ),
                    _StatusPill(status: record.status),
                    const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: Color(0xFFB0B6C0),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${record.productName}  •  ${record.stageName}',
                  style: const TextStyle(fontSize: 13.5, color: _C.textDark),
                ),
                const SizedBox(height: 8),
                Text(
                  'Produced ${_fmtQty(record.qtyProduced)}   '
                      'Wasted ${_fmtQty(record.qtyWasted)}',
                  style: const TextStyle(fontSize: 12.5, color: _C.textGrey),
                ),
                const SizedBox(height: 2),
                Text(
                  'By ${record.loggedByName} • ${_fmtDateTime(record.loggedAt)}',
                  style: const TextStyle(fontSize: 12, color: _C.textGrey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final ProductionStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      ProductionStatus.pending => (_C.amberSoft, _C.amber),
      ProductionStatus.verified => (_C.greenSoft, _C.green),
      ProductionStatus.rejected => (_C.redSoft, _C.red),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        statusLabel(status),
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

// ─────────────────────────── record detail sheet ────────────────────────────
class _RecordSheet extends StatelessWidget {
  const _RecordSheet({required this.record});

  final ProductionLog record;

  @override
  Widget build(BuildContext context) {
    final vp = context.watch<VerificationProvider>();
    final pending = record.status == ProductionStatus.pending;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: 12 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      record.batchCode,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _C.textDark,
                      ),
                    ),
                  ),
                  _StatusPill(status: record.status),
                ],
              ),
              const SizedBox(height: 12),
              _row('Product', record.productName),
              _row('Production stage', record.stageName),
              _row('Quantity produced', _fmtQty(record.qtyProduced)),
              _row('Quantity wasted', _fmtQty(record.qtyWasted)),
              if ((record.wastageReason ?? '').isNotEmpty)
                _row('Wastage reason', record.wastageReason!),
              _row('Submitted by', record.loggedByName),
              _row('Submitted at', _fmtDateTime(record.loggedAt)),
              if (record.verifiedByName != null)
                _row(
                  record.status == ProductionStatus.rejected
                      ? 'Rejected by'
                      : 'Verified by',
                  '${record.verifiedByName} • ${_fmtDateTime(record.verifiedAt)}',
                ),
              if ((record.rejectionReason ?? '').isNotEmpty)
                _row('Rejection reason', record.rejectionReason!),
              const SizedBox(height: 14),
              const Text(
                'Ingredient batches consumed',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _C.textDark,
                ),
              ),
              const SizedBox(height: 8),
              if (record.consumption.isEmpty)
                const Text(
                  'No ingredient consumption was recorded for this entry.',
                  style: TextStyle(fontSize: 12.5, color: _C.textGrey),
                )
              else
                for (final line in record.consumption)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _C.field,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.ingredientName,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _C.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lot ${line.lotNumber}'
                              '${line.storageLocation == null ? '' : ' • ${line.storageLocation}'}'
                              '${line.expiryDate == null ? '' : ' • exp ${_fmtDate(line.expiryDate)}'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: _C.textGrey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Consumed ${_fmtQty(line.qtyConsumed)} ${line.unit}'
                              '${line.qtyWasted > 0 ? '   Wasted ${_fmtQty(line.qtyWasted)} ${line.unit}' : ''}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: _C.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 10),
              if (pending)
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: vp.busy
                              ? null
                              : () => _reject(context, vp),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _C.redSoft,
                            foregroundColor: _C.red,
                            side: const BorderSide(color: _C.red),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Reject',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: vp.busy
                              ? null
                              : () => _approve(context, vp),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _C.green,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            vp.busy ? 'Working…' : 'Approve',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'This record has been actioned and can no longer be '
                        'edited (BR-06). Corrections are made with a new entry.',
                    style: TextStyle(fontSize: 12.5, color: _C.textGrey),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 132,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: _C.textGrey),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _C.textDark,
            ),
          ),
        ),
      ],
    ),
  );

  // FR-03 AC-01: approve, after an explicit confirmation (client feedback,
  // SRS Table 4.3: confirmation prompts added to UI-06).
  Future<void> _approve(
      BuildContext context,
      VerificationProvider vp,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approve this record?'),
        content: Text(
          'Approving ${record.batchCode} commits '
              '${_fmtQty(record.qtyProduced)} of ${record.productName} to '
              'finished-goods inventory. The record can no longer be edited.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await vp.approve(record);
    if (ok && context.mounted) Navigator.of(context).pop();
  }

  // FR-03 AC-02: reject with a reason; the reason is mandatory.
  Future<void> _reject(BuildContext context, VerificationProvider vp) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => const _RejectReasonDialog(),
    );
    if (reason == null || !context.mounted) return;
    final ok = await vp.reject(record, reason);
    if (ok && context.mounted) Navigator.of(context).pop();
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final problem = VerificationProvider.validateRejectionReason(
      _controller.text,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject record'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'The reason is sent back to the supervisor so the entry can be '
                'corrected and resubmitted.',
            style: TextStyle(fontSize: 13, color: _C.textGrey),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: 'e.g. Output quantity does not match the batch sheet',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _C.red),
          onPressed: _submit,
          child: const Text('Reject'),
        ),
      ],
    );
  }
}

// ─────────────────────────── shared bits ────────────────────────────────────
class _AccessDenied extends StatelessWidget {
  const _AccessDenied();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline, size: 44, color: _C.textGrey),
            SizedBox(height: 10),
            Text(
              'Access denied. You do not have permission to verify production '
                  'records.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: _C.textGrey),
            ),
          ],
        ),
      ),
    );
  }
}

String _fmtQty(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

String _fmtDate(DateTime? d) => d == null
    ? '-'
    : '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

String _fmtDateTime(DateTime? d) => d == null
    ? '-'
    : '${_fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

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
              const Expanded(
                child: Center(
                  child: Text.rich(
                    TextSpan(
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
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}