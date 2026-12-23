import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../settings/presentation/privacy_page.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import 'password_reset_page.dart';

/// Simple email shape check used by [validateAuthForm].
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Client-side validation for the auth form (QA-004).
/// Returns the message to show inline, or null when the input is valid.
String? validateAuthForm({
  required bool registerMode,
  required String name,
  required String email,
  required String password,
}) {
  final trimmedEmail = email.trim();
  if (registerMode && name.trim().isEmpty) {
    return 'Enter your name.';
  }
  if (trimmedEmail.isEmpty) {
    return 'Enter your email.';
  }
  if (!_emailPattern.hasMatch(trimmedEmail)) {
    return 'Invalid email address.';
  }
  if (password.isEmpty) {
    return 'Enter your password.';
  }
  if (registerMode && password.length < 8) {
    return 'Use at least 8 characters.';
  }
  return null;
}

/// Midnight Ledger auth — quiet, premium, no marketing fluff.
/// Supports both sign-in and sign-up. State lives in [AuthBloc].
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit(AuthFormState form) {
    final registerMode = form.mode == AuthMode.register;
    final validationError = validateAuthForm(
      registerMode: registerMode,
      name: _name.text,
      email: _email.text,
      password: _password.text,
    );
    if (validationError != null) {
      // Client-side failure: show inline, skip the network call entirely.
      context.read<AuthBloc>().add(AuthValidationError(validationError));
      return;
    }
    final bloc = context.read<AuthBloc>();
    if (registerMode) {
      bloc.add(
        AuthRegisterSubmitted(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
        ),
      );
    } else {
      bloc.add(
        AuthLoginSubmitted(email: _email.text.trim(), password: _password.text),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          previous is AuthFormState && current is AuthSecondFactor,
      listener: (_, _) => _password.clear(),
      builder: (context, state) {
        if (state is AuthSecondFactor) return _SecondFactorPage(state);
        final form = state is AuthFormState ? state : const AuthFormState();
        final registerMode = form.mode == AuthMode.register;

        return Scaffold(
          backgroundColor: LedgerTheme.bg,
          body: SafeArea(
            child: LayoutBuilder(
              // QA-006: scrollable so the form never overflows on small
              // screens or when the keyboard is open. ConstrainedBox +
              // IntrinsicHeight keep the Spacers working on tall screens.
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Spacer(),
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: LedgerTheme.accentDim,
                              borderRadius: BorderRadius.circular(
                                LedgerTheme.radiusTile,
                              ),
                            ),
                            child: Icon(
                              Icons.auto_awesome,
                              color: LedgerTheme.accent,
                              size: 28,
                            ),
                          ),
                          SizedBox(height: 24),
                          Text('Cuan', style: LedgerTheme.displaySerif(44)),
                          SizedBox(height: 8),
                          Text(
                            'Private finance, tracked by chat.',
                            style: LedgerTheme.bodyMedium.copyWith(
                              color: LedgerTheme.muted,
                              fontSize: 15,
                            ),
                          ),
                          SizedBox(height: 40),
                          if (registerMode) ...[
                            TextField(
                              controller: _name,
                              style: TextStyle(color: LedgerTheme.text),
                              decoration: InputDecoration(
                                hintText: 'Name',
                                prefixIcon: Icon(
                                  Icons.person_outline,
                                  color: LedgerTheme.muted,
                                ),
                              ),
                            ),
                            SizedBox(height: 14),
                          ],
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            style: TextStyle(color: LedgerTheme.text),
                            decoration: InputDecoration(
                              hintText: 'Email',
                              prefixIcon: Icon(
                                Icons.mail_outline,
                                color: LedgerTheme.muted,
                              ),
                            ),
                          ),
                          SizedBox(height: 14),
                          TextField(
                            controller: _password,
                            obscureText: true,
                            style: TextStyle(color: LedgerTheme.text),
                            decoration: InputDecoration(
                              hintText: 'Password',
                              prefixIcon: Icon(
                                Icons.lock_outline,
                                color: LedgerTheme.muted,
                              ),
                            ),
                            onSubmitted: (_) => _submit(form),
                          ),
                          if (form.errorMessage != null) ...[
                            SizedBox(height: 12),
                            Text(
                              form.errorMessage!,
                              style: TextStyle(color: LedgerTheme.expense),
                            ),
                          ],
                          SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: FilledButton(
                              onPressed: form.submitting
                                  ? null
                                  : () => _submit(form),
                              style: FilledButton.styleFrom(
                                backgroundColor: LedgerTheme.accent,
                                foregroundColor: LedgerTheme.onAccent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: form.submitting
                                  ? SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: LedgerTheme.onAccent,
                                      ),
                                    )
                                  : Text(
                                      registerMode ? 'Sign up' : 'Sign in',
                                      style: TextStyle(
                                        // Accent button bg — use onAccent for
                                        // readable contrast in both modes.
                                        color: LedgerTheme.onAccent,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                          SizedBox(height: 16),
                          if (!registerMode)
                            Center(
                              child: TextButton(
                                onPressed: form.submitting
                                    ? null
                                    : () {
                                        Navigator.push<void>(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => PasswordResetPage(
                                              email: _email.text.trim(),
                                            ),
                                          ),
                                        );
                                      },
                                child: const Text('Forgot password?'),
                              ),
                            ),
                          Center(
                            child: TextButton(
                              onPressed: form.submitting
                                  ? null
                                  : () {
                                      Navigator.push<void>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const PrivacyPage(),
                                        ),
                                      );
                                    },
                              child: const Text('Privacy policy'),
                            ),
                          ),
                          Center(
                            child: TextButton(
                              onPressed: form.submitting
                                  ? null
                                  : () => context.read<AuthBloc>().add(
                                      AuthModeToggled(),
                                    ),
                              child: Text(
                                registerMode
                                    ? 'Already have an account? Sign in'
                                    : 'New to Cuan? Sign up',
                                style: TextStyle(color: LedgerTheme.accent),
                              ),
                            ),
                          ),
                          Spacer(),
                          Center(
                            child: Text(
                              'Your money stays yours. Always.',
                              style: LedgerTheme.caption,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SecondFactorPage extends StatefulWidget {
  const _SecondFactorPage(this.state);
  final AuthSecondFactor state;

  @override
  State<_SecondFactorPage> createState() => _SecondFactorPageState();
}

class _SecondFactorPageState extends State<_SecondFactorPage> {
  final _controller = TextEditingController();
  bool _backup = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<AuthBloc>();
    final submitting = widget.state.submitting;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Two-step verification'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            _backup
                ? 'Enter an unused recovery code.'
                : 'Enter the code from your authenticator app.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            enabled: !submitting,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: _backup ? TextInputType.text : TextInputType.number,
            decoration: InputDecoration(
              labelText: _backup ? 'Recovery code' : 'Authenticator code',
            ),
          ),
          if (widget.state.errorMessage case final message?)
            Text(
              message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: submitting
                ? null
                : () {
                    bloc.add(
                      AuthSecondFactorSubmitted(
                        _controller.text,
                        backup: _backup,
                      ),
                    );
                  },
            child: Text(submitting ? 'Verifying…' : 'Verify'),
          ),
          TextButton(
            onPressed: submitting
                ? null
                : () => setState(() {
                    _backup = !_backup;
                    _controller.clear();
                  }),
            child: Text(_backup ? 'Use authenticator' : 'Use recovery code'),
          ),
          TextButton(
            onPressed: submitting
                ? null
                : () => bloc.add(const AuthSecondFactorCancelled()),
            child: const Text('Back to sign in'),
          ),
        ],
      ),
    );
  }
}
