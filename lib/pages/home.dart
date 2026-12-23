// EyeFlow – Home Dashboard (FR-01 AC-02, BR-07).
//
// ── Layout structure ─────────────────────────────────────────────────────────
//   EyeFlowScaffold
//     ├─ EyeFlowHeader (account button)
//     └─ ListView
//          ├─ _Greeting        name + role pill
//          ├─ SectionHeading   "Modules"
//          └─ _ModuleCard × n  one per module, dimmed + locked without access
//
// Role gating is unchanged: a module opens only when auth.can() allows one of
// its features, otherwise the same "no access" message is shown.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_shell.dart';
import 'bom.dart';
import 'inventory.dart';
import 'production.dart';
import 'reports.dart';
import 'tracking.dart';
import 'verification.dart';

class HomeDashboardPage extends StatelessWidget {
  const HomeDashboardPage({super.key});

  static const _modules = <_Module>[
    _Module(
      title: 'Inventory Management',
      subtitle: 'Receive raw materials, scan invoices & track stock',
      icon: Icons.inventory_2_outlined,
      tint: AppPalette.tintGreen,
      accent: AppPalette.success,
      features: {Feature.inventory},
      page: InventoryPage(),
    ),
    _Module(
      title: 'Production Tracking',
      subtitle: 'Create batches, record ingredients, output & wastage',
      icon: Icons.factory_outlined,
      tint: AppPalette.tintBlue,
      accent: AppPalette.info,
      features: {Feature.production},
      page: ProductionPage(),
    ),
    _Module(
      title: 'Production Verification',
      subtitle: 'Review and approve production records',
      icon: Icons.verified_outlined,
      tint: AppPalette.tintAmber,
      accent: AppPalette.warning,
      features: {Feature.verification},
      page: VerificationPage(),
    ),
    _Module(
      title: 'Batch Tracking',
      subtitle: 'Monitor and trace production batch progress',
      icon: Icons.track_changes_outlined,
      tint: AppPalette.tintTeal,
      accent: Color(0xFF0E7490),
      features: {Feature.batchTracking},
      page: BatchTrackingPage(),
    ),
    _Module(
      title: 'Bills of Materials',
      subtitle: 'Set up recipes & calculate raw material needs',
      icon: Icons.receipt_long_outlined,
      tint: AppPalette.tintRose,
      accent: AppPalette.brand,
      features: {Feature.bom},
      page: BomPage(),
    ),
    _Module(
      title: 'Reports, Costing & AI',
      subtitle: 'View manufacturing cost, wastage and ask AI',
      icon: Icons.insights_outlined,
      tint: AppPalette.tintViolet,
      accent: Color(0xFF6D28D9),
      features: {Feature.reports, Feature.aiAssistant},
      page: ReportsPage(),
    ),
  ];

  void _openAccountSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _AccountSheet(),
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
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (context) => module.page));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final unlocked = _modules.where((m) => m.features.any(auth.can)).length;

    return EyeFlowScaffold(
      header: EyeFlowHeader(
        actions: [
          IconButton(
            tooltip: 'Account',
            onPressed: () => _openAccountSheet(context),
            icon: const Icon(Icons.account_circle_outlined),
            color: Colors.white,
          ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.gutter,
          AppSpace.xxl,
          AppSpace.gutter,
          AppSpace.xxxl,
        ),
        children: [
          FadeSlideIn(
            child: _Greeting(
              name: user?.fullName ?? 'there',
              role: user == null ? null : roleLabel(user.role),
              onAvatarTap: () => _openAccountSheet(context),
            ),
          ),
          const SizedBox(height: AppSpace.xxxl),
          FadeSlideIn(
            delay: const Duration(milliseconds: 60),
            child: SectionHeading(
              title: 'Modules',
              subtitle: '$unlocked of ${_modules.length} available to you',
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          // Staggered so the list assembles itself rather than popping in.
          for (var i = 0; i < _modules.length; i++) ...[
            FadeSlideIn(
              delay: Duration(milliseconds: 110 + (i * 55)),
              child: _ModuleCard(
                module: _modules[i],
                locked: !_modules[i].features.any(auth.can),
                onTap: () => _onModuleTap(context, _modules[i], auth),
              ),
            ),
            if (i != _modules.length - 1) const SizedBox(height: AppSpace.md),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Greeting
// ─────────────────────────────────────────────────────────────────────────────
class _Greeting extends StatelessWidget {
  const _Greeting({
    required this.name,
    required this.role,
    required this.onAvatarTap,
  });

  final String name;
  final String? role;
  final VoidCallback onAvatarTap;

  /// First word of the full name, so the greeting stays short.
  String get _firstName => name.trim().split(' ').first;

  String get _initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, $_firstName',
                style: text.headlineMedium?.copyWith(color: AppPalette.ink),
              ),
              const SizedBox(height: AppSpace.sm),
              if (role != null)
                StatusPill(
                  label: role!,
                  icon: Icons.badge_outlined,
                  color: AppPalette.brand,
                  background: AppPalette.brandSoft,
                )
              else
                Text(
                  'Signed in',
                  style: text.bodyMedium?.copyWith(color: AppPalette.muted),
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.md),
        // Avatar doubles as the account button.
        Semantics(
          button: true,
          label: 'Account menu',
          child: Material(
            color: AppPalette.ink,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onAvatarTap,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Text(
                    _initial,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Account sheet — same actions as the old dialog (view details, log out).
// ─────────────────────────────────────────────────────────────────────────────
class _AccountSheet extends StatelessWidget {
  const _AccountSheet();

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.gutter,
          0,
          AppSpace.gutter,
          AppSpace.gutter,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              user?.fullName ?? 'Account',
              style: text.titleLarge?.copyWith(color: AppPalette.ink),
            ),
            if (user != null) ...[
              const SizedBox(height: AppSpace.xs),
              Text(
                user.email,
                style: text.bodyMedium?.copyWith(color: AppPalette.muted),
              ),
              const SizedBox(height: AppSpace.md),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusPill(
                  label: roleLabel(user.role),
                  icon: Icons.badge_outlined,
                  color: AppPalette.brand,
                  background: AppPalette.brandSoft,
                ),
              ),
            ],
            const SizedBox(height: AppSpace.xxl),
            PrimaryActionButton(
              label: 'LOG OUT',
              icon: Icons.logout_rounded,
              onPressed: () {
                Navigator.of(context).pop();
                auth.logout();
              },
            ),
            const SizedBox(height: AppSpace.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Module card
// ─────────────────────────────────────────────────────────────────────────────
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
    final text = Theme.of(context).textTheme;

    return AppCard(
      onTap: onTap,
      shadow: !locked,
      color: locked ? AppPalette.lineSoft : AppPalette.surface,
      borderColor: AppPalette.line,
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Row(
        children: [
          // Tinted icon tile.
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: locked ? AppPalette.line : module.tint,
              borderRadius: BorderRadius.circular(AppRadius.field),
            ),
            child: Icon(
              module.icon,
              size: 24,
              color: locked ? AppPalette.faint : module.accent,
            ),
          ),
          const SizedBox(width: AppSpace.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  module.title,
                  style: text.titleMedium?.copyWith(
                    color: locked ? AppPalette.muted : AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                // Locked state carries a word, not just colour (NFR-07).
                Text(
                  locked ? 'No access for your role' : module.subtitle,
                  style: text.bodySmall?.copyWith(
                    color: locked ? AppPalette.faint : AppPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Icon(
            locked ? Icons.lock_outline_rounded : Icons.chevron_right_rounded,
            size: 20,
            color: locked ? AppPalette.faint : AppPalette.muted,
          ),
        ],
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
    required this.accent,
    required this.features,
    required this.page,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final Color accent;
  final Set<Feature> features;
  final Widget page;
}
