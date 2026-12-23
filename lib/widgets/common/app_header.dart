// EyeFlow – the shared black app shell header used on every page.
//
// Previously each page carried its own private copy of this widget. They now
// all delegate here, so the header looks identical app-wide and only has to be
// restyled in one place.

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The "EYE FLOW" wordmark. [compact] is the in-header size, the larger size
/// is used for hero/branding moments such as the login screen.
class EyeFlowWordmark extends StatelessWidget {
  const EyeFlowWordmark({
    super.key,
    this.size = 20,
    this.baseColor = Colors.white,
    this.accentColor = AppPalette.brand,
  });

  final double size;
  final Color baseColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: size * 0.06,
          height: 1.1,
        ),
        children: [
          TextSpan(
            text: 'EYE ',
            style: TextStyle(color: baseColor),
          ),
          TextSpan(
            text: 'FLOW',
            style: TextStyle(color: accentColor),
          ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

/// Flat dark header bar. Shows a back button automatically when the route can
/// be popped, keeps the wordmark optically centred, and respects the notch.
class EyeFlowHeader extends StatelessWidget implements PreferredSizeWidget {
  const EyeFlowHeader({
    super.key,
    this.showBack,
    this.actions = const <Widget>[],
    this.subtitle,
  });

  /// Defaults to "show it when there is something to pop".
  final bool? showBack;

  /// Trailing icon buttons (already tinted white by the theme).
  final List<Widget> actions;

  /// Optional small caption under the wordmark (e.g. the module name).
  final String? subtitle;

  @override
  Size get preferredSize => Size.fromHeight(subtitle == null ? 56 : 72);

  @override
  Widget build(BuildContext context) {
    final canPop = showBack ?? Navigator.of(context).canPop();
    // A fixed 48px gutter on both sides keeps the wordmark dead-centre
    // regardless of how many actions there are.
    final trailingWidth = actions.isEmpty ? 48.0 : null;

    return Material(
      color: AppPalette.shell,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: preferredSize.height,
          child: Row(
            children: [
              SizedBox(
                width: 48,
                child: canPop
                    ? IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                        color: Colors.white,
                      )
                    : null,
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    EyeFlowWordmark(size: 20),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!.toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xB3FFFFFF),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingWidth != null)
                SizedBox(width: trailingWidth)
              else
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: actions),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
