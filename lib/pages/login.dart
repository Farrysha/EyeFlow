// EyeFlow – Login (FR-01, UC-01, UI-01)
//
// Emails and passwords sign in through AuthProvider, which checks them against
// Supabase Auth and loads the Home Dashboard based on the user's role access.
// On success the gate in main.dart switches to the dashboard.
//
// ── Layout structure ─────────────────────────────────────────────────────────
//   EyeFlowScaffold                     dark letterbox + light canvas
//     ├─ EyeFlowHeader                  wordmark bar
//     └─ SafeArea > SingleChildScrollView     ← never overflows behind keyboard
//          └─ AnimatedSwitcher          cross-fades Login ⇄ Sign-up notice
//               ├─ _LoginForm           brand mark, 2 fields, CTA, divider
//               └─ _SignUpNotice        "accounts are created by Management"
//
// Only the presentation changed: the controllers, the validation rule and the
// AuthProvider call are the same as before.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_shell.dart';

/// Which panel the card is currently showing.
enum _AuthPanel { login, signUp }

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Unchanged: the same controllers the previous version used.
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _hidePassword = true;
  _AuthPanel _panel = _AuthPanel.login;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // FR-01 Input and Action: send typed credentials to AuthProvider.
  // The form check mirrors AuthProvider's own "must not be empty" rule, so the
  // message appears under the field instead of only after a round trip.
  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<AuthProvider>().login(_email.text, _password.text);
  }

  void _info(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showPanel(_AuthPanel panel) {
    FocusScope.of(context).unfocus();
    setState(() => _panel = panel);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return EyeFlowScaffold(
      header: const EyeFlowHeader(),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          // Generous breathing room; bottom padding clears the keyboard.
          padding: const EdgeInsets.fromLTRB(
            AppSpace.gutter,
            AppSpace.xxxl,
            AppSpace.gutter,
            AppSpace.xxl,
          ),
          child: AnimatedSize(
            duration: AppMotion.normal,
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: AppMotion.normal,
              switchInCurve: AppMotion.curve,
              switchOutCurve: Curves.easeIn,
              // Slide the outgoing panel left, the incoming one in from the
              // right — a directional cross-fade between Login and Sign-up.
              transitionBuilder: (child, animation) {
                final slide = Tween<Offset>(
                  begin: Offset(_panel == _AuthPanel.signUp ? 0.08 : -0.08, 0),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(position: slide, child: child),
                );
              },
              child: _panel == _AuthPanel.login
                  ? _LoginForm(
                      key: const ValueKey(_AuthPanel.login),
                      formKey: _formKey,
                      email: _email,
                      password: _password,
                      hidePassword: _hidePassword,
                      loading: auth.loading,
                      error: auth.error,
                      onTogglePassword: () =>
                          setState(() => _hidePassword = !_hidePassword),
                      onSubmit: _submit,
                      onForgotPassword: () => _info(
                        'Please contact the administrator to reset your password.',
                      ),
                      onCreateAccount: () => _showPanel(_AuthPanel.signUp),
                    )
                  : _SignUpNotice(
                      key: const ValueKey(_AuthPanel.signUp),
                      onBack: () => _showPanel(_AuthPanel.login),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Login panel
// ─────────────────────────────────────────────────────────────────────────────
class _LoginForm extends StatelessWidget {
  const _LoginForm({
    super.key,
    required this.formKey,
    required this.email,
    required this.password,
    required this.hidePassword,
    required this.loading,
    required this.error,
    required this.onTogglePassword,
    required this.onSubmit,
    required this.onForgotPassword,
    required this.onCreateAccount,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController email;
  final TextEditingController password;
  final bool hidePassword;
  final bool loading;
  final String? error;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;
  final VoidCallback onForgotPassword;
  final VoidCallback onCreateAccount;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Brand mark + greeting (staggered entrance) ───────────────────────
        const FadeSlideIn(child: Center(child: _BrandMark())),
        const SizedBox(height: AppSpace.xxl),
        FadeSlideIn(
          delay: const Duration(milliseconds: 60),
          child: Column(
            children: [
              Text(
                'Welcome back',
                textAlign: TextAlign.center,
                style: text.headlineMedium?.copyWith(color: AppPalette.ink),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'Sign in to continue to your EyeFlow workspace.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: AppPalette.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xxxl),

        // ── Credentials card ────────────────────────────────────────────────
        FadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    label: 'EMAIL',
                    controller: email,
                    hint: 'name@example.com',
                    prefixIcon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    enabled: !loading,
                    // Same rule AuthProvider applies — kept deliberately loose
                    // because staff may sign in with a username.
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                        ? 'Please enter your email or username.'
                        : null,
                  ),
                  const SizedBox(height: AppSpace.xl),
                  AppTextField(
                    label: 'PASSWORD',
                    controller: password,
                    hint: '••••••••',
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: hidePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    enabled: !loading,
                    onFieldSubmitted: (_) => onSubmit(),
                    validator: (value) => (value == null || value.isEmpty)
                        ? 'Please enter your password.'
                        : null,
                    // Show / hide toggle.
                    suffix: IconButton(
                      onPressed: onTogglePassword,
                      tooltip: hidePassword ? 'Show password' : 'Hide password',
                      icon: Icon(
                        hidePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                    ),
                  ),

                  // Password reset is not built: Management manages accounts
                  // (UC-02).
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: loading ? null : onForgotPassword,
                      child: const Text('Forgot password?'),
                    ),
                  ),

                  // FR-01 exception flows: the message set by AuthProvider
                  // (invalid credentials, no profile, offline, …).
                  // AnimatedSize keeps the card from snapping open.
                  AnimatedSize(
                    duration: AppMotion.fast,
                    curve: AppMotion.curve,
                    child: error == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.lg),
                            child: _ErrorBanner(message: error!),
                          ),
                  ),

                  // FR-01 AC-01: valid credentials lead to the dashboard.
                  PrimaryActionButton(
                    label: 'SIGN IN',
                    icon: Icons.arrow_forward_rounded,
                    loading: loading,
                    onPressed: onSubmit,
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Divider + sign-up route ─────────────────────────────────────────
        const SizedBox(height: AppSpace.xxl),
        FadeSlideIn(
          delay: const Duration(milliseconds: 180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LabeledDivider(label: "Don't have an account?"),
              const SizedBox(height: AppSpace.xl),
              // Self sign-up is not allowed: Management creates accounts and
              // assigns roles (FR-01, UC-02).
              OutlinedButton.icon(
                onPressed: loading ? null : onCreateAccount,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 19),
                label: const Text('CREATE AN ACCOUNT'),
              ),
              const SizedBox(height: AppSpace.xxl),
              Text(
                'Access is granted by role. Contact Management if a module is locked.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppPalette.faint),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sign-up panel — explains the same thing the old snackbar said, with a way
// back to the form. No third-party sign-in is offered: accounts come from
// Management only.
// ─────────────────────────────────────────────────────────────────────────────
class _SignUpNotice extends StatelessWidget {
  const _SignUpNotice({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: _BrandMark(icon: Icons.badge_outlined)),
        const SizedBox(height: AppSpace.xxl),
        Text(
          'Accounts are created\nby Management',
          textAlign: TextAlign.center,
          style: text.headlineMedium?.copyWith(color: AppPalette.ink),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          'EyeFlow does not allow self sign-up. Your administrator creates the '
          'account and assigns the role that unlocks your modules.',
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: AppPalette.muted),
        ),
        const SizedBox(height: AppSpace.xxxl),
        AppCard(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            children: const [
              _NoticeRow(
                icon: Icons.contact_support_outlined,
                title: 'Ask your administrator',
                body: 'Request an account and the role you need.',
              ),
              SizedBox(height: AppSpace.xl),
              _NoticeRow(
                icon: Icons.verified_user_outlined,
                title: 'Receive your credentials',
                body: 'You will be given an email and a password to sign in.',
              ),
              SizedBox(height: AppSpace.xl),
              _NoticeRow(
                icon: Icons.login_rounded,
                title: 'Sign in here',
                body: 'Your dashboard shows only the modules you can access.',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xxl),
        PrimaryActionButton(
          label: 'BACK TO SIGN IN',
          icon: Icons.arrow_back_rounded,
          onPressed: onBack,
        ),
      ],
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(
            color: AppPalette.brandSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 19, color: AppPalette.brand),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.titleMedium?.copyWith(color: AppPalette.ink),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: text.bodySmall?.copyWith(color: AppPalette.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Pieces
// ─────────────────────────────────────────────────────────────────────────────

/// Rounded brand badge that replaces the old stacked-circles avatar.
class _BrandMark extends StatelessWidget {
  const _BrandMark({this.icon = Icons.remove_red_eye_outlined});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: AppPalette.brand,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33C81E24),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Icon(icon, size: 38, color: Colors.white),
    );
  }
}

/// Inline error block for AuthProvider messages.
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: AppPalette.dangerSoft,
        borderRadius: AppRadius.fieldShape,
        border: Border.all(color: AppPalette.brandBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 19,
            color: AppPalette.danger,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppPalette.danger,
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
