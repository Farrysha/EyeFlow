// EyeFlow – Login (FR-01, UC-01, UI-01)
// Login Page for the EyeFlow app.
// Emails and passwords signs in through AuthProvider, which checks them against Supabase Auth
// and loads the Home Dashboard Page based on user's role access.
//
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

const _red = Color(0xFFC0120C);
const _lavender = Color(0xFFFBF5FF);

/// On success the gate in main.dart switches to the dashboard
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // FR-01 Input and Action : send typed credentials to AuthProvider.
  void _submit() {
    FocusScope.of(context).unfocus();
    context.read<AuthProvider>().login(_email.text, _password.text);
  }

  void _info(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _EyeFlowHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'LOGIN',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _red,
                            fontSize: 52,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Center(child: _Avatar()),
                        const _ConnectorLines(height: 44, twin: true),
                        _LabeledField(
                          label: 'EMAIL',
                          controller: _email,
                          hint: 'name@example.com',
                          keyboard: TextInputType.emailAddress,
                          action: TextInputAction.next,
                        ),
                        const _ConnectorLines(height: 26),
                        _LabeledField(
                          label: 'PASSWORD',
                          controller: _password,
                          hint: '••••••••••••',
                          obscure: _hidePassword,
                          action: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                          trailing: GestureDetector(
                            onTap: () =>
                                setState(() => _hidePassword = !_hidePassword),
                            child: Container(
                              width: 52,
                              margin: const EdgeInsets.only(left: 4),
                              color: Colors.black,
                              alignment: Alignment.center,
                              child: Icon(
                                _hidePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                        // Password reset is not built.
                        // Management is the one who manages accounts (UC-02).
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => _info(
                              'Please contact the administrator to reset your password.',
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                            ),
                            child: const Text(
                              'Forgot Password?',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                        // FR-01 exception flows: shows the message set by AuthProvider
                        // (for example invalid messages)
                        if (auth.error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              auth.error!,
                              style: const TextStyle(
                                color: _red,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        // FR-01 AC-01: valid credentials leads to dashboard.
                        FilledButton(
                          onPressed: auth.loading ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.black54,
                            minimumSize: const Size.fromHeight(62),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.zero,
                            ),
                          ),
                          child: auth.loading
                              ? const SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: Colors.white,
                                  ),
                                )
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'LOGIN',
                                      style: TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Icon(
                                      Icons.play_arrow,
                                      color: _red,
                                      size: 32,
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 22),
                        const Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 3,
                                child: ColoredBox(color: _red),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                "Don't have an account?",
                                style: TextStyle(
                                  color: _red,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Expanded(
                              child: SizedBox(
                                height: 3,
                                child: ColoredBox(color: _red),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        // Self sign-up is not allowed as management is the one who creates accounts and
                        // assigns roles (FR-01, UC-02)
                        OutlinedButton(
                          onPressed: () => _info(
                            'Accounts are created by Management. Please contact your administrator.',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.black,
                            side: const BorderSide(width: 4),
                            minimumSize: const Size.fromHeight(62),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.zero,
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'SIGN UP',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 10),
                              Icon(Icons.play_arrow, color: _red, size: 32),
                            ],
                          ),
                        ),
                      ],
                    ),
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
    return const ColoredBox(
      color: Colors.black,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Center(
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
                children: [
                  TextSpan(
                    text: 'EYE ',
                    style: TextStyle(color: Colors.white),
                  ),
                  TextSpan(
                    text: 'FLOW',
                    style: TextStyle(color: _red),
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

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 128,
      height: 128,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Colors.black,
        shape: BoxShape.circle,
      ),
      child: Container(
        width: 100,
        height: 100,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: _lavender,
          shape: BoxShape.circle,
        ),
        child: Container(
          width: 78,
          height: 78,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Colors.black,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.person, color: _lavender, size: 58),
        ),
      ),
    );
  }
}

/// The red lines linking the avatar and the two fields in the design.
class _ConnectorLines extends StatelessWidget {
  const _ConnectorLines({required this.height, this.twin = false});

  final double height;
  final bool twin;

  @override
  Widget build(BuildContext context) {
    Widget line() => Container(
      width: 5,
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF200000), _red],
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: twin ? [line(), const SizedBox(width: 18), line()] : [line()],
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.keyboard,
    this.action,
    this.onSubmitted,
    this.trailing,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final bool obscure;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      color: _red,
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              color: Colors.white,
              alignment: Alignment.center,
              child: TextField(
                controller: controller,
                obscureText: obscure,
                keyboardType: keyboard,
                textInputAction: action,
                onSubmitted: onSubmitted,
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(color: Colors.grey),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ),
            ),
          ),
          trailing ?? const SizedBox(width: 6),
        ],
      ),
    );
  }
}
