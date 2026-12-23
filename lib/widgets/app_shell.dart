// EyeFlow — Shared UI building blocks.
//
// These replace the copy-pasted header/card/button code that each page used to
// carry. Layout contract for a typical page:
//
//   EyeFlowScaffold                      ← dark status bar + letterboxing
//     └─ EyeFlowHeader                   ← wordmark, optional back button
//     └─ body (scrollable)
//          └─ FadeSlideIn                ← staggered entrance animation
//               └─ AppCard / SectionHeading / PrimaryActionButton ...
//
// Everything here is pure Flutter + the tokens in theme/app_theme.dart.

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Branding
// ─────────────────────────────────────────────────────────────────────────────

/// The "EYE FLOW" wordmark: white "EYE", brand-red "FLOW".
class EyeFlowWordmark extends StatelessWidget {
  const EyeFlowWordmark({super.key, this.fontSize = 19, this.onDark = true});

  final double fontSize;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'EYE ',
            style: TextStyle(color: onDark ? Colors.white : AppPalette.ink),
          ),
          const TextSpan(
            text: 'FLOW',
            style: TextStyle(color: AppPalette.brand),
          ),
        ],
      ),
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: 2.2,
        height: 1.1,
      ),
    );
  }
}

/// Dark top bar used on every screen. Keeps a 56 dp bar under the status bar
/// and finishes with a 2 dp brand underline instead of a drop shadow.
class EyeFlowHeader extends StatelessWidget {
  const EyeFlowHeader({
    super.key,
    this.showBack = false,
    this.actions = const <Widget>[],
    this.onBack,
  });

  final bool showBack;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppPalette.shell,
        border: Border(
          bottom: BorderSide(color: AppPalette.brand, width: 2),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              // Reserve equal width on both sides so the wordmark stays centred.
              SizedBox(
                width: 52,
                child: showBack
                    ? IconButton(
                        tooltip: 'Back',
                        onPressed:
                            onBack ?? () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                        color: Colors.white,
                      )
                    : null,
              ),
              const Expanded(child: Center(child: EyeFlowWordmark())),
              SizedBox(
                width: 52,
                child: actions.isEmpty
                    ? null
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: actions,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Page shell: dark letterbox on wide screens, light canvas for the content,
/// and a max width so the UI stays readable on tablets/desktop.
class EyeFlowScaffold extends StatelessWidget {
  const EyeFlowScaffold({
    super.key,
    required this.child,
    this.header,
    this.maxWidth = 560,
    this.resizeToAvoidBottomInset = true,
    this.floatingActionButton,
  });

  final Widget child;
  final Widget? header;
  final double maxWidth;
  final bool resizeToAvoidBottomInset;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.shell,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      floatingActionButton: floatingActionButton,
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: ColoredBox(
            color: AppPalette.canvas,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (header != null) header!,
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Motion
// ─────────────────────────────────────────────────────────────────────────────

/// Fades and lifts its child into place once, on first build.
/// Use an increasing [delay] on sibling items for a staggered entrance.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 18,
    this.duration = AppMotion.slow,
  });

  final Widget child;
  final Duration delay;
  final double offset;
  final Duration duration;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.curve,
  );

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _curve.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Scales its child down slightly while pressed — the tactile feedback that
/// ripples alone don't give on large buttons and cards.
///
/// Uses [Listener] rather than GestureDetector so it never competes for the
/// gesture: the tap still reaches the InkWell or button inside it.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = 0.97,
  });

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool value) {
    // Releasing always resets, even if the child was disabled mid-press
    // (e.g. a CTA that flipped to its loading state under the finger).
    if (value && !widget.enabled) return;
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: AppMotion.fast,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Surfaces & text
// ─────────────────────────────────────────────────────────────────────────────

/// White rounded panel with a hairline border and soft shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.onTap,
    this.color = AppPalette.surface,
    this.borderColor = AppPalette.line,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.cardShape,
        border: Border.all(color: borderColor),
        boxShadow: shadow ? AppShadow.card : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                borderRadius: AppRadius.cardShape,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );

    return PressScale(enabled: onTap != null, child: decorated);
  }
}

/// Section title with optional supporting line and trailing widget.
class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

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
                title,
                style: text.headlineSmall?.copyWith(color: AppPalette.ink),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  subtitle!,
                  style: text.bodyMedium?.copyWith(color: AppPalette.muted),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpace.md), trailing!],
      ],
    );
  }
}

/// Small coloured status badge — always pairs colour with a word (NFR-07).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.icon,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Centred icon + message for empty screens and unbuilt modules.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: AppPalette.brandSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: AppPalette.brand),
            ),
            const SizedBox(height: AppSpace.xl),
            Text(
              title,
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(color: AppPalette.ink),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpace.sm),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: AppPalette.muted),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpace.xxl),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Controls
// ─────────────────────────────────────────────────────────────────────────────

/// Full-width primary call to action.
/// Swaps its label for a spinner while [loading] and ignores taps in that state.
class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;

    return PressScale(
      enabled: enabled,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(minimumSize: Size.fromHeight(height)),
        // AnimatedSwitcher keeps the button from "jumping" when the label is
        // swapped for the spinner.
        child: AnimatedSwitcher(
          duration: AppMotion.normal,
          child: loading
              ? const SizedBox(
                  key: ValueKey('loading'),
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Row(
                  key: const ValueKey('label'),
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label),
                    if (icon != null) ...[
                      const SizedBox(width: AppSpace.sm),
                      Icon(icon, size: 19),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Label + TextFormField pair with a prefix icon, consistent spacing and the
/// shared focus/error borders from the theme.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.prefixIcon,
    this.suffix,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onFieldSubmitted,
    this.autofillHints,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffix;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;
  final Iterable<String>? autofillHints;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppPalette.inkSoft,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          validator: validator,
          onFieldSubmitted: onFieldSubmitted,
          autofillHints: autofillHints,
          enabled: enabled,
          style: const TextStyle(
            fontSize: 15.5,
            color: AppPalette.ink,
            fontWeight: FontWeight.w500,
          ),
          cursorColor: AppPalette.brand,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
            suffixIcon: suffix,
          ),
        ),
      ],
    );
  }
}

/// Horizontal rule with centred text — the "or continue with" style divider.
class LabeledDivider extends StatelessWidget {
  const LabeledDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppPalette.line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          child: Text(
            label,
            style: const TextStyle(
              color: AppPalette.muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Expanded(child: Divider(color: AppPalette.line)),
      ],
    );
  }
}
