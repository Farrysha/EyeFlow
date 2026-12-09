import 'package:flutter/material.dart';

class EyeFlowColors {
  static const Color background = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF15241C);
  static const Color textMuted = Color(0xFF6B7A72);
  static const Color border = Color(0xFFE6EAE8);

  static const Color green = Color(0xFF2D5F46); // primary button
  static const Color greenSoft = Color(0xFFE8F3EC); // "Verified Records" card
  static const Color amberSoft = Color(0xFFFDF4E0); // "Pending Review" card
  static const Color amberText = Color(0xFF8A6A1C); // pending numbers / chip
}

class VerificationRecord {
  final String batchNo;
  final String productName;
  final int units;
  final String status;

  const VerificationRecord({
    required this.batchNo,
    required this.productName,
    required this.units,
    this.status = 'Pending',
  });
}

class VerificationPage extends StatefulWidget {
  const VerificationPage({super.key});

  @override
  State<VerificationPage> createState() => _VerificationPageState();
}

class _VerificationPageState extends State<VerificationPage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  // Sample data matching the prototype. Replace with your database/API data.
  final List<VerificationRecord> _records = const [
    VerificationRecord(
      batchNo: 'B-2044',
      productName: 'Ha Ha Slice - Original',
      units: 500,
    ),
    VerificationRecord(
      batchNo: 'B-2045',
      productName: 'Pico Stix Chicken',
      units: 400,
    ),
    VerificationRecord(
      batchNo: 'B-2046',
      productName: 'Pico O & O Cheese Rings',
      units: 350,
    ),
    VerificationRecord(
      batchNo: 'B-2047',
      productName: 'Pico Stix Cuttlefish',
      units: 400,
    ),
  ];

  final int _pendingReview = 8;
  final int _verifiedRecords = 12;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VerificationRecord> get _filteredRecords {
    if (_query.trim().isEmpty) return _records;
    final q = _query.toLowerCase();
    return _records
        .where((r) =>
    r.batchNo.toLowerCase().contains(q) ||
        r.productName.toLowerCase().contains(q))
        .toList();
  }

  void _onReviewRecord(VerificationRecord record) {
    // TODO: navigate to the record detail / approval page.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Reviewing ${record.batchNo}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = _filteredRecords;

    return Scaffold(
      backgroundColor: EyeFlowColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            const Divider(height: 1, thickness: 1, color: EyeFlowColors.border),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  _buildStatsRow(),
                  const SizedBox(height: 20),
                  const Text(
                    'Pending Production Records',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: EyeFlowColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildSearchField(),
                  const SizedBox(height: 14),
                  if (records.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'No matching records.',
                          style: TextStyle(color: EyeFlowColors.textMuted),
                        ),
                      ),
                    )
                  else
                    ...records.map(
                          (record) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _RecordCard(
                          record: record,
                          onReview: () => _onReviewRecord(record),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left,
                size: 26, color: EyeFlowColors.textDark),
            onPressed: () => Navigator.maybePop(context),
            tooltip: 'Back',
          ),
          const SizedBox(width: 2),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Verification',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: EyeFlowColors.textDark,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Review production submission',
                style: TextStyle(
                  fontSize: 13,
                  color: EyeFlowColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            label: 'Pending Review',
            value: _pendingReview.toString().padLeft(2, '0'),
            background: EyeFlowColors.amberSoft,
            valueColor: EyeFlowColors.amberText,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Verified Records',
            value: _verifiedRecords.toString(),
            background: EyeFlowColors.greenSoft,
            valueColor: EyeFlowColors.textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EyeFlowColors.border),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        style: const TextStyle(fontSize: 14, color: EyeFlowColors.textDark),
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          prefixIcon: Icon(Icons.search,
              size: 18, color: EyeFlowColors.textMuted),
          prefixIconConstraints: BoxConstraints(minWidth: 38, minHeight: 20),
          hintText: 'Search batch number or product...',
          hintStyle: TextStyle(fontSize: 14, color: EyeFlowColors.textMuted),
        ),
      ),
    );
  }
}

/// The two summary tiles at the top of the page.
class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color background;
  final Color valueColor;

  const _StatCard({
    required this.label,
    required this.value,
    required this.background,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: EyeFlowColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// One pending production record card.
class _RecordCard extends StatelessWidget {
  final VerificationRecord record;
  final VoidCallback onReview;

  const _RecordCard({required this.record, required this.onReview});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EyeFlowColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                record.batchNo,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: EyeFlowColors.textDark,
                ),
              ),
              _StatusChip(label: record.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${record.productName}  •  ${record.units} units',
            style: const TextStyle(
              fontSize: 13,
              color: EyeFlowColors.textMuted,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: ElevatedButton(
              onPressed: onReview,
              style: ElevatedButton.styleFrom(
                backgroundColor: EyeFlowColors.green,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Review Record',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The small amber "Pending" pill.
class _StatusChip extends StatelessWidget {
  final String label;

  const _StatusChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: EyeFlowColors.amberSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: EyeFlowColors.amberText,
        ),
      ),
    );
  }
}