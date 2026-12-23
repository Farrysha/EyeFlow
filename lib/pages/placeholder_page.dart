// EyeFlow – Placeholder for modules that are not built yet (e.g. Batch
// Tracking). Shows the module name with a clear "coming soon" empty state
// instead of a blank screen.

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_shell.dart';

class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    super.key,
    required this.title,
    this.icon = Icons.construction_outlined,
    this.message =
        'This module is on the way. It will appear here once it is released.',
  });

  final String title;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return EyeFlowScaffold(
      header: const EyeFlowHeader(showBack: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.gutter,
              AppSpace.xxl,
              AppSpace.gutter,
              0,
            ),
            child: SectionHeading(title: title),
          ),
          Expanded(
            child: FadeSlideIn(
              child: AppEmptyState(
                icon: icon,
                title: 'Coming soon',
                message: message,
                action: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, size: 19),
                  label: const Text('BACK TO DASHBOARD'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
