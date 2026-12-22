// EyeFlow — UI-06 Production Verification (FR-03, UC-04).
//
// Verification Staff review production entries submitted by FR-02 and either
// approve them (UC-04.1) or reject them with a reason (UC-04.2).
//
// Opened from the Home Dashboard, which already gates it on
// Feature.verification:
//   Navigator.push(context, MaterialPageRoute(builder: (_) => const VerificationPage()));
//
// To preview the screen without a database (FR-02 is still a placeholder), use:
//   Navigator.push(context, MaterialPageRoute(builder: (_) => VerificationPage.demo()));
//
// Accessibility (NFR-07, SRS 3.1.1): tap targets >= 48 dp, body text >= 14 sp,
// and every status carries an icon and a word, never colour alone.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/verification_models.dart';
import '../providers/auth_provider.dart';
import '../providers/verification_provider.dart';
import '../services/verification_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Palette — matches UI-04 (production.dart) so the two screens look like one app
// ─────────────────────────────────────────────────────────────────────────────
class _C {
  static const red = Color(0xFFD01C1C);
  static const redSoft = Color(0xFFFFF1F1);
  static const background = Color(0xFFF4F6FB);
  static const card = Colors.white;
  static const cardBorder = Color(0xFFDDE3F0);
  static const field = Color(0xFFF3F5FA);
  static const textDark = Color(0xFF151B2E);
  static const textGrey = Color(0xFF8A93A6);
  static const green = Color(0xFF1E8E3E);
  static const greenSoft = Color(0xFFE8F5EC);
  static const amber = Color(0xFF9A6700);
  static const amberSoft = Color(0xFFFFF4D4);
}

Color _statusColor(VerificationStatus s) => switch (s) {
  VerificationStatus.pending => _C.amber,
  VerificationStatus.verified => _C.green,
  VerificationStatus.rejected => _C.red,
};

Color _statusTint(VerificationStatus s) => switch (s) {
  VerificationStatus.pending => _C.amberSoft,
  VerificationStatus.verified => _C.greenSoft,
  VerificationStatus.rejected => _C.redSoft,
};

// ─────────────────────────────────────────────────────────────────────────────
// Entry point
// ─────────────────────────────────────────────────────────────────────────────

class VerificationPage extends StatelessWidget {
  /// Live screen: reads Supabase and takes the signed-in user from FR-01.
  const VerificationPage({super.key}) : _demoRepository = null;

  /// Offline preview with sample data, for demos and screenshots while FR-02
  /// is still a placeholder. Does not touch AuthProvider or the network.
  VerificationPage.demo({super.key})
      : _demoRepository = InMemoryVerificationRepository(
    latency: const Duration(milliseconds: 350),
  );

  final VerificationRepository? _demoRepository;

  @override
  Widget build(BuildContext context) {
    final demo = _demoRepository;
    // FR-01 owns the role table; FR-03 only reads the answer.
    final auth = demo == null ? context.read<AuthProvider>() : null;

    return ChangeNotifierProvider<VerificationProvider>(
      create: (_) => VerificationProvider(
        repository: demo ?? SupabaseVerificationRepository(),
        verifierId: auth?.user?.id ?? 'VER-DEMO',
        isVerificationStaff: auth?.can(Feature.verification) ?? true,
      )..load(),
      child: const _VerificationView(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Queue screen
// ─────────────────────────────────────────────────────────────────────────────

class _VerificationView extends StatefulWidget {
  const _VerificationView();

  @override
  State<_VerificationView> createState() => _VerificationViewState();
}

class _VerificationViewState extends State<_VerificationView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vp = context.watch<VerificationProvider>();

    return Scaffold(
      backgroundColor: _C.background,
      body: Column(
        children: [
          const _EyeFlowHeader(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PRODUCTION VERIFICATION',
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                          color: Color(0xFF1A1D26),
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Review and approve production records',
                        style: TextStyle(fontSize: 14, color: _C.textGrey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _StatusTabs(
                  active: vp.tab,
                  onChanged: (s) => vp.setTab(s),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _SearchField(
                    controller: _search,
                    onChanged: vp.setQuery,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(child: _body(context, vp)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, VerificationProvider vp) {
    // FR-03 exception 3 / pre-condition: a non-verifier gets no queue at all.
    if (!vp.isVerificationStaff) {
      return const _Notice(
        icon: Icons.lock_outline,
        title: 'Access denied',
        message: VerificationProvider.msgAccessDenied,
      );
    }
    if (vp.loading && !vp.hasLoaded) {
      return const Center(child: CircularProgressIndicator(color: _C.red));
    }
    if (vp.error != null && !vp.hasLoaded) {
      return _Notice(
        icon: Icons.wifi_off,
        title: 'Could not load records',
        message: vp.error!,
        action: ('Try again', vp.refresh),
      );
    }

    final records = vp.visibleRecords;
    if (records.isEmpty) {
      return RefreshIndicator(
        color: _C.red,
        onRefresh: vp.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.12),
            _Notice(
              icon: statusIcon(vp.tab),
              title: 'No ${statusLabel(vp.tab).toLowerCase()} records',
              message: switch (vp.tab) {
                VerificationStatus.pending =>
                'Production entries submitted by supervisors will appear here '
                    'for review.',
                VerificationStatus.verified =>
                'Approved records are listed here with the verifier and time.',
                VerificationStatus.rejected =>
                'Rejected records are listed here with the reason given.',
              },
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: _C.red,
      onRefresh: vp.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        itemCount: records.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _RecordCard(
          record: records[i],
          onTap: () => _openDetail(context, vp, records[i]),
        ),
      ),
    );
  }

  void _openDetail(
      BuildContext context,
      VerificationProvider vp,
      ProductionRecord record,
      ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider<VerificationProvider>.value(
          value: vp,
          child: _RecordDetailPage(record: record),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Detail screen — FR-03 action step 2, then Approve / Reject
// ─────────────────────────────────────────────────────────────────────────────

class _RecordDetailPage extends StatelessWidget {
  const _RecordDetailPage({required this.record});

  /// Immutable snapshot taken from the queue. The page pops itself once a
  /// decision succeeds, so it never has to follow the record between tabs.
  final ProductionRecord record;

  @override
  Widget build(BuildContext context) {
    final vp = context.watch<VerificationProvider>();
    final busy = vp.busyId == record.prodLogId;

    return Scaffold(
      backgroundColor: _C.background,
      body: Column(
        children: [
          const _EyeFlowHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          record.productName,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _C.textDark,
                          ),
                        ),
                      ),
                      _StatusChip(status: record.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${record.displayId}  •  ${record.stageName} stage',
                    style: const TextStyle(fontSize: 14, color: _C.textGrey),
                  ),
                  const SizedBox(height: 16),

                  // FR-03 action step 2: quantities produced and wasted.
                  _SectionCard(
                    title: 'Production Entry',
                    child: Column(
                      children: [
                        _KeyValue('Quantity produced', _qty(record.qtyProduced)),
                        _KeyValue(
                          'Quantity wasted',
                          '${_qty(record.qtyWasted)}  '
                              '(${record.wastagePercent.toStringAsFixed(1)}%)',
                          highlight: record.wastagePercent >= 10,
                        ),
                        if (record.wastageReason?.isNotEmpty ?? false)
                          _KeyValue('Wastage reason', record.wastageReason!),
                        _KeyValue('Submitted by', record.loggedByName),
                        _KeyValue('Submitted at', _timestamp(record.loggedAt)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // FR-03 action step 2: ingredient batches consumed.
                  _SectionCard(
                    title: 'Ingredients Consumed',
                    child: record.consumed.isEmpty
                        ? const Text(
                      'No ingredient consumption was recorded against '
                          'this entry.',
                      style: TextStyle(fontSize: 14, color: _C.textGrey),
                    )
                        : Column(
                      children: [
                        for (final b in record.consumed)
                          _ConsumedRow(batch: b),
                        if (!record.hasLotDetail) const _NoLotNotice(),
                      ],
                    ),
                  ),

                  if (record.status == VerificationStatus.rejected &&
                      (record.rejectionReason?.isNotEmpty ?? false)) ...[
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'Reason for Rejection',
                      child: Text(
                        record.rejectionReason!,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: _C.textDark,
                        ),
                      ),
                    ),
                  ],

                  if (record.verifiedAt != null) ...[
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'Verification Record',
                      child: Column(
                        children: [
                          _KeyValue(
                            'Decided by',
                            record.verifiedByName ?? record.verifiedBy ?? '-',
                          ),
                          _KeyValue('Decided at', _timestamp(record.verifiedAt)),
                        ],
                      ),
                    ),
                  ],

                  if (!record.isPending) ...[
                    const SizedBox(height: 14),
                    const _LockedNotice(),
                  ],
                ],
              ),
            ),
          ),
          // UC-04.1 / UC-04.2 are offered only while the record is Pending
          // (post-condition: a verified record can no longer be edited).
          if (record.isPending) _decisionBar(context, vp, record, busy),
        ],
      ),
    );
  }

  Widget _decisionBar(
      BuildContext context,
      VerificationProvider vp,
      ProductionRecord record,
      bool busy,
      ) {
    return Container(
      color: _C.background,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _reject(context, vp, record),
                  icon: const Icon(Icons.close, size: 20),
                  label: const Text(
                    'Reject',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _C.red,
                    backgroundColor: _C.redSoft,
                    side: const BorderSide(color: _C.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: busy ? null : () => _approve(context, vp, record),
                  icon: busy
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.check, size: 20),
                  label: const Text(
                    'Approve',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Approve (UC-04.1) ──────────────────────────────────────────────────────
  Future<void> _approve(
      BuildContext context,
      VerificationProvider vp,
      ProductionRecord record,
      ) async {
    // Confirmation dialog: client feedback, Table 4.3 item 4.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve this record?'),
        content: Text(
          '${record.displayId} — ${record.productName} (${record.stageName}).\n\n'
              'Approving commits the inventory movements. The record can no longer '
              'be edited afterwards.',
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: _C.green),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final ok = await vp.approve(record);
    if (!context.mounted) return;
    _report(context, vp);
    if (ok) Navigator.of(context).maybePop();
  }

  // ── Reject with reason (UC-04.2) ───────────────────────────────────────────
  Future<void> _reject(
      BuildContext context,
      VerificationProvider vp,
      ProductionRecord record,
      ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => _RejectReasonDialog(record: record),
    );
    if (reason == null || !context.mounted) return;

    final ok = await vp.reject(record, reason);
    if (!context.mounted) return;
    _report(context, vp);
    if (ok) Navigator.of(context).maybePop();
  }

  void _report(BuildContext context, VerificationProvider vp) {
    final message = vp.error ?? vp.info;
    if (message == null) return;
    final failed = vp.error != null;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: failed ? _C.red : _C.green,
          duration: const Duration(seconds: 4),
        ),
      );
    vp.clearMessages();
  }
}

/// FR-03 exception 1: a rejection cannot be submitted without a reason.
class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog({required this.record});

  final ProductionRecord record;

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
    final problem = VerificationProvider.validateReason(_controller.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject this record?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'The record returns to ${widget.record.loggedByName} for correction '
                'and the provisional stock movements are reversed.',
            style: const TextStyle(fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            maxLength: 300,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Reason for rejection',
              hintText: 'Explain what the supervisor needs to correct',
              errorText: _error,
              filled: true,
              fillColor: _C.field,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: _C.red),
          child: const Text('Reject'),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Pieces
// ─────────────────────────────────────────────────────────────────────────────

class _StatusTabs extends StatelessWidget {
  const _StatusTabs({required this.active, required this.onChanged});

  final VerificationStatus active;
  final ValueChanged<VerificationStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final s in VerificationStatus.values) ...[
            _tab(s),
            const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }

  Widget _tab(VerificationStatus s) {
    final selected = s == active;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => onChanged(s),
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? _statusTint(s) : _C.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? _statusColor(s) : _C.cardBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                statusIcon(s),
                size: 18,
                color: selected ? _statusColor(s) : _C.textGrey,
              ),
              const SizedBox(width: 6),
              Text(
                statusLabel(s),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? _statusColor(s) : _C.textGrey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 14, color: _C.textDark),
        decoration: InputDecoration(
          hintText: 'Search product, record or supervisor',
          hintStyle: const TextStyle(fontSize: 14, color: _C.textGrey),
          prefixIcon: const Icon(Icons.search, size: 20, color: _C.textGrey),
          filled: true,
          fillColor: _C.card,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _C.cardBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _C.cardBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _C.red, width: 1.2),
          ),
        ),
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record, required this.onTap});

  final ProductionRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _C.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _C.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      record.productName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _C.textDark,
                      ),
                    ),
                  ),
                  _StatusChip(status: record.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${record.displayId}  •  ${record.stageName}',
                style: const TextStyle(fontSize: 14, color: _C.textGrey),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _Metric(label: 'Produced', value: _qty(record.qtyProduced)),
                  const SizedBox(width: 18),
                  _Metric(
                    label: 'Wasted',
                    value: _qty(record.qtyWasted),
                    warn: record.wastagePercent >= 10,
                  ),
                  const SizedBox(width: 18),
                  _Metric(
                    label: 'Batches',
                    value: record.consumed.length.toString(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: _C.textGrey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      record.loggedByName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, color: _C.textGrey),
                    ),
                  ),
                  Text(
                    _relative(record.loggedAt),
                    style: const TextStyle(fontSize: 14, color: _C.textGrey),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.warn = false});

  final String label;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: _C.textGrey),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: warn ? _C.red : _C.textDark,
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final VerificationStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _statusTint(status),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _statusColor(status)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon(status), size: 15, color: _statusColor(status)),
          const SizedBox(width: 4),
          Text(
            statusLabel(status),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _statusColor(status),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsumedRow extends StatelessWidget {
  const _ConsumedRow({required this.batch});

  final ConsumedBatch batch;

  @override
  Widget build(BuildContext context) {
    final expired = batch.isExpired;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  batch.ingredientName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _C.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        batch.hasLot
                            ? 'Lot ${batch.lotNumber ?? "-"}'
                            : 'Lot not recorded',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: _C.textGrey,
                          fontStyle:
                          batch.hasLot ? FontStyle.normal : FontStyle.italic,
                        ),
                      ),
                    ),
                    if (expired) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _C.redSoft,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _C.red),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.warning_amber, size: 13, color: _C.red),
                            SizedBox(width: 3),
                            Text(
                              'Expired',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _C.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${_qty(batch.qtyConsumed)} ${batch.unit}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _C.textDark,
            ),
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _C.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _C.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _C.textDark,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue(this.label, this.value, {this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: _C.textGrey),
            ),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: highlight ? _C.red : _C.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// FR-02 currently records which ingredient was used, not which lot. Without a
/// lot, a rejection cannot put the quantity back on a specific ingredient batch
/// (FR-03 action step 5, BR-02, NFR-05), so the verifier is told plainly.
class _NoLotNotice extends StatelessWidget {
  const _NoLotNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _C.amberSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.amber),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: _C.amber),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'No ingredient lot was recorded for this entry, so rejecting it '
                  'will not restore quantities to a specific batch.',
              style: TextStyle(fontSize: 14, height: 1.4, color: _C.amber),
            ),
          ),
        ],
      ),
    );
  }
}

/// Post-condition of FR-03: an actioned record is locked (BR-01, BR-06).
class _LockedNotice extends StatelessWidget {
  const _LockedNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _C.field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.cardBorder),
      ),
      child: const Row(
        children: [
          Icon(Icons.lock_outline, size: 18, color: _C.textGrey),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'This record has been actioned and can no longer be edited. '
                  'Corrections are made with a new adjustment entry.',
              style: TextStyle(fontSize: 14, height: 1.4, color: _C.textGrey),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final act = action;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: _C.textGrey),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _C.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.4, color: _C.textGrey),
            ),
            if (act != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: act.$2,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _C.red,
                    side: const BorderSide(color: _C.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(act.$1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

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

// ─────────────────────────────────────────────────────────────────────────────
// Formatting
// ─────────────────────────────────────────────────────────────────────────────

String _qty(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

String _two(int v) => v.toString().padLeft(2, '0');

String _timestamp(DateTime? t) => t == null
    ? '-'
    : '${_two(t.day)}/${_two(t.month)}/${t.year}  ${_two(t.hour)}:${_two(t.minute)}';

String _relative(DateTime? t) {
  if (t == null) return '-';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  return '${_two(t.day)}/${_two(t.month)}';
}