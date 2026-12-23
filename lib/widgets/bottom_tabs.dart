// EyeFlow — tabs fixed at the bottom of a page.
//
// Used by Production tracking and Reports, so switching view never needs
// scrolling. Put it in Scaffold.bottomNavigationBar; anything passed as [above]
// (e.g. the Submit button) stays fixed on top of the tabs.

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class BottomTab {
  const BottomTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class BottomTabs extends StatelessWidget {
  const BottomTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    this.above,
  });

  final List<BottomTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final Widget? above;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppPalette.surface,
        border: Border(top: BorderSide(color: AppPalette.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?above,
          NavigationBarTheme(
            data: NavigationBarThemeData(
              iconTheme: WidgetStateProperty.resolveWith(
                    (states) => IconThemeData(
                  size: 24,
                  color: states.contains(WidgetState.selected)
                      ? AppPalette.brand
                      : AppPalette.muted,
                ),
              ),
              labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: states.contains(WidgetState.selected)
                      ? AppPalette.brand
                      : AppPalette.muted,
                ),
              ),
            ),
            child: NavigationBar(
              height: 62,
              elevation: 0,
              backgroundColor: AppPalette.surface,
              surfaceTintColor: Colors.transparent,
              indicatorColor: AppPalette.brandSoft,
              selectedIndex: selected,
              onDestinationSelected: onSelected,
              destinations: [
                for (final t in tabs)
                  NavigationDestination(icon: Icon(t.icon), label: t.label),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
