import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import 'inventory.dart';
import 'production.dart';
import 'reports.dart';
import 'verification.dart';
import 'tracking.dart';
import 'bom.dart';

class HomeDashboardPage extends StatelessWidget {
  const HomeDashboardPage({super.key});

  static const _modules = <_Module>[
    _Module(
      title: 'INVENTORY MANAGEMENT',
      subtitle: 'Receive raw materials, scan invoices & track stock',
      icon: Icons.view_in_ar_outlined,
      tint: Color(0xFFE5F7EC),
      features: {Feature.inventory},
      page: InventoryPage(),
    ),
    _Module(
      title: 'PRODUCTION TRACKING',
      subtitle: 'Create batches, record ingredients, output & wastage',
      icon: Icons.factory_outlined,
      tint: Color(0xFFE7EEFB),
      features: {Feature.production},
      page: ProductionPage(),
    ),
    _Module(
      title: 'PRODUCTION VERIFICATION',
      subtitle: 'Review and approve production records',
      icon: Icons.shield_outlined,
      tint: Color(0xFFFFF4D4),
      features: {Feature.verification},
      page: VerificationPage(),
    ),
    _Module(
      title: 'BATCH TRACKING',
      subtitle: 'Monitor and trace production batch progress',
      icon: Icons.track_changes_outlined,
      tint: Color(0xFFDFF3F5),
      features: {Feature.batchTracking},
      page: BatchTrackingPage(),
    ),
    _Module(
      title: 'BILLS OF MATERIALS',
      subtitle: 'Set up recipes & calculate raw material needs.',
      icon: Icons.list_alt_outlined,
      tint: Color(0xFFFFE9E5),
      features: {Feature.bom},
      page: BomPage(),
    ),
    _Module(
      title: 'REPORT, COSTING & AI ASSISTANT',
      subtitle: 'View manufacturing cost, wastage and ask AI',
      icon: Icons.receipt_long_outlined,
      tint: Color(0xFFF3E8FF),
      features: {Feature.reports, Feature.aiAssistant},
      page: ReportsPage(),
    ),
  ];

  void _openAccountDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => const _AccountDialog(),
    );
  }

  void _onModuleTap(BuildContext context, _Module module, AuthProvider auth) {
    if (!module.features.any(auth.can)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('You have no access to this.')),
        );
      return;
    }
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => module.page));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1E),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: double.infinity),
          child: ColoredBox(
            color: const Color(0xFFF6F7FB),
            child: Column(
              children: [
                const _EyeFlowHeader(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'HOME DASHBOARD',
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
                                  'Select any button',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF9AA1AD),
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _LoginAvatar(
                            initial: (auth.user?.fullName.isNotEmpty ?? false)
                                ? auth.user!.fullName[0].toUpperCase()
                                : '?',
                            onPressed: () => _openAccountDialog(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      for (final module in _modules) ...[
                        _ModuleCard(
                          module: module,
                          locked: !module.features.any(auth.can),
                          onTap: () => _onModuleTap(context, module, auth),
                        ),
                        const SizedBox(height: 14),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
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
          child: Center(
            child: RichText(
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
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginAvatar extends StatelessWidget {
  const _LoginAvatar({required this.initial, required this.onPressed});

  final String initial;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Account menu',
      child: Material(
        color: const Color(0xFFE6E8ED),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: Text(
                initial,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF8B919C),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountDialog extends StatelessWidget {
  const _AccountDialog();

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    return AlertDialog(
      title: Text(user?.fullName ?? 'Account'),
      content: Text(
        user == null ? '' : '${roleLabel(user.role)}\n${user.email}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            auth.logout();
          },
          child: const Text('Log out'),
        ),
      ],
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.module,
    required this.locked,
    required this.onTap,
  });

  final _Module module;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cardColor = locked ? const Color(0xFFECEDF1) : Colors.white;
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: Material(
        color: cardColor,
        elevation: 0,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              boxShadow: locked
                  ? const []
                  : const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 10, 16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: locked ? const Color(0xFFDADCE2) : module.tint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      module.icon,
                      color: const Color(0xFF1F2430),
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          module.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.15,
                            color: Color(0xFF1A1D26),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          locked
                              ? 'You have no access to this'
                              : module.subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.3,
                            color: locked
                                ? const Color(0xFFB3261E)
                                : const Color(0xFF8E95A3),
                            fontWeight: locked
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    locked ? Icons.lock_outline : Icons.chevron_right,
                    color: const Color(0xFFB0B6C0),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Module {
  const _Module({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
    required this.features,
    required this.page,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final Set<Feature> features;
  final Widget page;
}
